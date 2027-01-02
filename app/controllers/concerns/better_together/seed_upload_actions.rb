# frozen_string_literal: true

module BetterTogether
  # The JSON steps of a direct-to-storage packet upload, for the new platform wizard's seed import step.
  # The including controller supplies the target platform, the storage check and the import replacement rules.
  module SeedUploadActions
    extend ActiveSupport::Concern

    # Opens an upload, or returns the unfinished one for the same file with the parts already stored.
    def start_seed_upload
      return render_not_found unless wizard

      prepare_seed_upload
      reason = seed_upload_rejection
      return render_upload_error(reason) if reason

      # Set on a resumed upload too: the site may be reached at another address than when it was opened.
      ::BetterTogether::Seeds::UploadCors.allow_origin!(@platform, request.base_url)
      render json: upload_state(find_or_open_upload)
    end

    def sign_seed_upload_part
      import = open_upload
      return unless import

      number = params[:part_number].to_i
      if ::BetterTogether::Seeds::DirectUpload.part_size(import, number).zero?
        return render_upload_error(t('better_together.new_platform_setup_steps.upload_errors.no_such_part'))
      end

      # An upload in progress is not expired. Parts are signed in parallel, so the row's version is left alone.
      ::BetterTogether::SeedImport.where(id: import.id).update_all(updated_at: Time.current) # rubocop:disable Rails/SkipsModelValidations
      render json: { url: ::BetterTogether::Seeds::DirectUpload.part_url(import, number) }
    end

    def complete_seed_upload
      import = open_upload
      return unless import
      return render_incomplete_upload(import) unless ::BetterTogether::Seeds::DirectUpload.complete!(import)

      ::BetterTogether::Seeds::PreviewJob.perform_later(import.id) if keep_seed_import?(import)
      render json: { location: seed_import_step_path }
    rescue Aws::S3::Errors::NoSuchUpload
      render_upload_error(t('better_together.new_platform_setup_steps.seed_import_changed'))
    end

    private

    def prepare_seed_upload
      @platform = target_platform
      authorize ::BetterTogether::SeedImport.new(platform: @platform), :create?
    end

    def seed_upload_rejection
      return t('better_together.new_platform_setup_steps.upload_errors.unavailable') unless
        ::BetterTogether::Seeds::DirectUpload.available_for?(@platform)
      return t('better_together.new_platform_setup_steps.seed_import_running') if current_seed_import&.live?

      storage_rejection || ::BetterTogether::Seeds::DirectUpload.rejection_for(upload_filename, upload_byte_size)
    end

    def find_or_open_upload
      upload = ::BetterTogether::Seeds::DirectUpload
      file = { filename: upload_filename, byte_size: upload_byte_size, modified: params[:modified].to_i }
      upload.resumable(@platform, **file) || upload.start!(@platform, **file)
    end

    def upload_filename
      File.basename(params[:filename].to_s)
    end

    def upload_byte_size
      params[:byte_size].to_i
    end

    # The upload named in the request, if it is this platform's and still open.
    def open_upload
      prepare_seed_upload
      import = ::BetterTogether::SeedImport.open_upload_for(@platform)
      return import if import && import.id == params[:import_id]

      render_upload_error(t('better_together.new_platform_setup_steps.seed_import_changed'))
      nil
    end

    def render_incomplete_upload(import)
      render_upload_error(t('better_together.new_platform_setup_steps.upload_errors.missing_parts'), upload_state(import))
    end

    def upload_state(import)
      { import_id: import.id, part_size: ::BetterTogether::Seeds::DirectUpload::PART_SIZE,
        part_count: ::BetterTogether::Seeds::DirectUpload.part_count(import),
        stored: ::BetterTogether::Seeds::DirectUpload.stored_parts(import).keys }
    end

    def render_upload_error(reason, state = {})
      render json: state.merge(error: reason), status: :unprocessable_entity
    end

    # The browser may only reach the bucket if this page's policy names it.
    def allow_upload_origin
      return unless ::BetterTogether::Seeds::DirectUpload.available_for?(@platform)

      @direct_upload = true
      policy = request.content_security_policy&.clone
      return unless policy

      policy.connect_src(*policy.directives['connect-src'], ::BetterTogether::Seeds::DirectUpload.origin_for(@platform))
      request.content_security_policy = policy
    end
  end
end
