# frozen_string_literal: true

module BetterTogether
  # The issue form's file: one chosen from those the person may use, or a PDF sent with the form.
  module PublicationIssueFile
    extend ActiveSupport::Concern

    included do
      helper_method :selectable_issue_files
    end

    private

    def selectable_issue_files
      files = BetterTogether::UploadPolicy::SelectableScope.new(pundit_user, BetterTogether::Upload)
                                                           .resolve.joins(file_attachment: :blob)
                                                           .where(active_storage_blobs: { content_type: 'application/pdf' })
                                                           .includes(file_attachment: :blob).to_a
      # The file the issue already has stays listed, whoever added it.
      current = BetterTogether::Upload.find_by(id: @issue&.upload_id_in_database)
      current && files.exclude?(current) ? [current, *files] : files
    end

    # A file kept from before needs no check; a newly chosen one must be on the person's list.
    def check_chosen_file
      return unless @issue.upload_id_changed? && @issue.upload_id
      return if selectable_issue_files.any? { |file| file.id == @issue.upload_id }

      @issue.upload_id = @issue.upload_id_was
      @file_error = t('better_together.publications.form.file_not_available')
    end

    # A sent PDF is saved, privately, before the issue, so a mistake elsewhere does not lose it.
    def attach_sent_file
      sent = params.dig(:publication_issue, :file)
      return recall_sent_file if sent.blank?

      upload = build_issue_upload(sent)
      authorize upload, :create?
      return @file_error = t('better_together.publications.form.not_a_pdf') unless pdf?(sent)
      return @issue.upload = @sent_upload = upload if upload.save

      @file_error = upload.errors.full_messages.to_sentence
    end

    # A PDF sent with an attempt that failed comes back as a chosen file, and still counts as sent.
    def recall_sent_file
      id = params.dig(:publication_issue, :sent_upload_id)
      return if id.blank? || id != @issue.upload_id

      @sent_upload = @issue.upload if @issue.upload&.creator_id == helpers.current_person&.id
    end

    def build_issue_upload(sent)
      BetterTogether::Upload.new(
        file: sent, name: @issue.title.presence || sent.original_filename, privacy: 'private',
        creator: helpers.current_person, platform: Current.platform
      )
    end

    def pdf?(sent)
      # By content only: a name ending in .pdf proves nothing.
      Marcel::Magic.by_magic(sent.tempfile)&.type == 'application/pdf'
    end
  end
end
