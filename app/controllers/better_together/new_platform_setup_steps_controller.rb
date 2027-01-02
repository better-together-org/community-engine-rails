# frozen_string_literal: true

module BetterTogether
  # Handles the new_platform_setup wizard steps for a single provisioning run,
  # identified by params[:platform_id] (the draft Platform from
  # NewPlatformSetupController#start). WizardStepsController#update is an
  # unimplemented stub, so each step is hand-written here, mirroring
  # SetupWizardStepsController.
  class NewPlatformSetupStepsController < WizardStepsController # rubocop:todo Metrics/ClassLength
    include SeedUploadActions

    # Serialises uploads and confirms for a platform without blocking behind a running import, whose inserts hold
    # a key-share lock on the platform row.
    SEED_IMPORT_LOCK = 'FOR NO KEY UPDATE'

    # Form classes are hardcoded per action rather than resolved dynamically
    # via WizardStepDefinition#form_class + SafeClassResolver, matching
    # SetupWizardStepsController's precedent.

    skip_before_action :determine_wizard_outcome, only: %i[
      update_welcome create_platform_identity create_domain create_steward_account
      create_invite_members create_storage create_seed_import confirm_seed_import retry_seed_import launch_platform
      start_seed_upload sign_seed_upload_part complete_seed_upload
    ]
    before_action :authorize_target_platform
    before_action :ensure_wizard_incomplete

    WIZARD_STORAGE_NAME = 'Platform storage'

    # --- Step 1: welcome -------------------------------------------------

    def welcome
      find_or_create_wizard_step
      render wizard_step_definition.template
    end

    def update_welcome
      if params[:locale].present? && I18n.available_locales.map(&:to_s).include?(params[:locale])
        I18n.locale = params[:locale].to_sym
      end
      mark_current_step_as_completed
      wizard.reload
      determine_wizard_outcome
    end

    # --- Step 2: platform_identity ----------------------------------------

    def platform_identity
      find_or_create_wizard_step
      @platform = target_platform
      @form = ::BetterTogether::NewPlatformIdentityForm.new(@platform)
      render wizard_step_definition.template
    end

    def create_platform_identity # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
      @platform = target_platform
      @form = ::BetterTogether::NewPlatformIdentityForm.new(@platform)

      if @form.validate(platform_identity_params)
        ActiveRecord::Base.transaction do
          @platform.assign_attributes(platform_identity_params)

          if @platform.save!
            adopt_platform_identity
            mark_current_step_as_completed
            wizard.reload
            determine_wizard_outcome
            return
          end
        end
      end

      @platform.assign_attributes(platform_identity_params) if platform_identity_params.present?
      flash.now[:alert] = t('.flash.please_address_errors')
      render wizard_step_definition.template, status: :unprocessable_entity
    rescue ActiveRecord::RecordInvalid => e
      @platform = e.record
      flash.now[:alert] = e.record.errors.full_messages.to_sentence
      render wizard_step_definition.template, status: :unprocessable_entity
    end

    # --- Step 3: domain (optional — reuses PlatformDomain from PR #1677) ---

    def domain
      find_or_create_wizard_step
      @platform = target_platform
      @host_apex = host_apex_hostname
      @platform_domain = @platform.platform_domains.build
      render wizard_step_definition.template
    end

    def create_domain # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
      @platform = target_platform

      # An explicit "Skip" click, or a blank hostname, both mean the steward
      # is skipping this optional step — the platform already has a primary
      # domain synced from its host_url (Platform#sync_primary_platform_domain!);
      # an extra domain is opt-in.
      if params[:skip_step].present? || domain_params[:hostname].blank?
        mark_current_step_as_completed
        wizard.reload
        determine_wizard_outcome
        return
      end

      @platform_domain = @platform.platform_domains.build(domain_params)

      if @platform_domain.save
        mark_current_step_as_completed
        wizard.reload
        determine_wizard_outcome
      else
        @host_apex = host_apex_hostname
        flash.now[:alert] = t('.flash.please_address_errors')
        render wizard_step_definition.template, status: :unprocessable_entity
      end
    end

    # --- Step 4: steward_account -------------------------------------------

    def steward_account
      find_or_create_wizard_step
      @user = ::BetterTogether::User.new
      @user.build_person
      @form = ::BetterTogether::NewPlatformStewardForm.new(@user)
      render wizard_step_definition.template
    end

    def create_steward_account # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
      @form = ::BetterTogether::NewPlatformStewardForm.new(::BetterTogether::User.new)

      if @form.validate(steward_params)
        ::BetterTogether::TenantPlatformProvisioningService.provision_steward_for_existing_platform!(
          platform: target_platform,
          user: ::BetterTogether::User.new(steward_params)
        )

        mark_current_step_as_completed
        wizard.reload
        determine_wizard_outcome
        return
      end

      @user = ::BetterTogether::User.new(steward_params)
      @user.build_person unless @user.person
      flash.now[:alert] = t('.flash.please_address_errors')
      render wizard_step_definition.template, status: :unprocessable_entity
    rescue ActiveRecord::RecordInvalid => e
      @user = e.record
      @user.build_person unless @user.person
      flash.now[:alert] = e.record.errors.full_messages.to_sentence
      render wizard_step_definition.template, status: :unprocessable_entity
    end

    # --- Step 5: invite_members (optional — reuses PlatformInvitation) ----

    def invite_members
      find_or_create_wizard_step
      @platform = target_platform
      @invitation = @platform.invitations.new
      @sent_invitations = @platform.invitations.order(:created_at)
      render wizard_step_definition.template
    end

    # Not authorized via PlatformInvitationPolicy: its permission grant isn't
    # guaranteed to exist yet for a just-created steward. Reuses
    # authorize_target_platform (PlatformPolicy#update?) instead, same as
    # create_domain.
    def create_invite_members # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
      @platform = target_platform

      # An explicit "Skip"/"Continue" click, or a blank invitee_email, both
      # mean the steward is done inviting members for now — mirrors
      # create_domain's identical skip_step/blank-field pattern.
      if params[:skip_step].present? || invite_member_params[:invitee_email].blank?
        mark_current_step_as_completed
        wizard.reload
        determine_wizard_outcome
        return
      end

      @invitation = @platform.invitations.new(invite_member_params) do |invitation|
        invitation.invitable = @platform
        invitation.inviter = invitation_inviter
        invitation.status = 'pending'
        invitation.valid_from = Time.zone.now
        invitation.locale = I18n.locale
        invitation.community_role_id ||= default_community_role&.id
      end

      if @invitation.save
        # Redisplay the same step (rather than advancing) so the steward can
        # send additional invitations, or click "Continue" (skip_step) once done.
        redirect_to new_platform_setup_step_invite_members_path(platform_id: @platform.to_param),
                    notice: t('.flash.invitation_sent', email: @invitation.invitee_email)
      else
        @sent_invitations = @platform.invitations.order(:created_at)
        flash.now[:alert] = t('.flash.please_address_errors')
        render wizard_step_definition.template, status: :unprocessable_entity
      end
    end

    # --- Step 6: storage (optional: the host's storage is the default) ----

    def storage
      return head(:not_found) unless wizard_step_definition

      find_or_create_wizard_step
      load_wizard_storage
      @storage_configuration.service_type = 's3_compatible' if @storage_configuration.new_record?
      render wizard_step_definition.template
    end

    # "skip_step" keeps the host's storage. Otherwise the platform's own bucket is tested first, and only a passing
    # one is saved and made the platform's storage; a failure leaves what was there.
    def create_storage
      # A wizard started before this step existed must not have another step completed in its place.
      return head(:not_found) unless wizard_step_definition

      load_wizard_storage
      return keep_default_storage if params[:skip_step].present?

      @storage_configuration.assign_attributes(wizard_storage_params)
      authorize @storage_configuration, :provision?
      return render_storage_step unless acceptable_storage?

      test_and_activate_storage
    end

    # --- Step 7: seed_import (optional) ----------------------------------

    # Shows whichever stage the import is in: nothing staged, a staged packet awaiting confirmation,
    # an import running or finished.
    def seed_import
      find_or_create_wizard_step
      load_seed_import_state
      render wizard_step_definition.template
    end

    # Stores an uploaded packet and checks it in the background. Only the continue button ("skip_step") moves on.
    def create_seed_import
      @platform = target_platform
      return skip_seed_import if params[:skip_step].present?
      return render_not_found unless wizard

      authorize ::BetterTogether::SeedImport.new(platform: @platform), :create?
      stage_seed_import
    end

    # Plants the checked packet in the background. Only a preview with no errors can be confirmed.
    def confirm_seed_import
      @platform = target_platform
      reason = storage_rejection
      return reject_seed_import(reason) if reason

      import = queue_shown_seed_import
      return redirect_to(seed_import_step_path) unless import

      ::BetterTogether::Seeds::PlantJob.perform_later(import.id)
      redirect_to seed_import_step_path, notice: t('.flash.import_started')
    end

    # Checks a failed or stalled packet again; it is confirmed again before anything is written.
    def retry_seed_import
      @platform = target_platform
      import = shown_seed_import
      return redirect_to(seed_import_step_path) unless import&.retryable?

      authorize import, :update?
      reason = storage_rejection
      return reject_seed_import(reason) if reason

      import.update!(status: 'staged', failure_reason: nil, report: {})
      ::BetterTogether::Seeds::PreviewJob.perform_later(import.id)
      redirect_to seed_import_step_path
    end

    # --- Step 8: review_and_launch (read-only recap + final confirmation) -

    # A genuinely new pattern (no prior "review and confirm" step exists
    # elsewhere) — read-only recap of everything collected so far, built by
    # querying the already-persisted draft target_platform directly rather
    # than any in-memory hand-off between steps.
    def review_and_launch
      find_or_create_wizard_step
      @platform = target_platform
      @additional_platform_domains = @platform.platform_domains.where(primary_flag: false)
      @steward = @platform.primary_community&.creator
      @invitations = @platform.invitations
      render wizard_step_definition.template
    end

    # No fields to collect — just a confirmation. Completing this step lets
    # determine_wizard_outcome discover the wizard is now fully complete.
    def launch_platform
      mark_current_step_as_completed
      wizard.reload
      determine_wizard_outcome
    end

    private

    # One configuration per wizard run, so a corrected key pair updates it instead of adding another.
    def load_wizard_storage
      @platform = target_platform
      @storage_configuration = @platform.storage_configurations.find_or_initialize_by(name: WIZARD_STORAGE_NAME)
    end

    def wizard_storage_params
      permitted = params.require(:storage_configuration).permit(:service_type, :endpoint, :bucket, :region,
                                                                :access_key_id, :secret_access_key)
      # Keys are write-only: a blank field keeps the saved one.
      permitted.reject { |key, value| key.to_s.end_with?('_key', '_key_id') && value.blank? }
    end

    def render_storage_step
      render wizard_step_definition.template, status: :unprocessable_entity
    end

    def acceptable_storage?
      if @storage_configuration.local?
        @storage_configuration.errors.add(:service_type, :inclusion)
      elsif saved_keys_for_new_endpoint?
        @storage_configuration.errors.add(:base, t('better_together.new_platform_setup_steps.storage_keys_required'))
      elsif @storage_configuration.location_changed? && @storage_configuration.holds_files?
        @storage_configuration.errors.add(:base, t('better_together.new_platform_setup_steps.storage_holds_files'))
      else
        return @storage_configuration.valid?
      end
      false
    end

    # Saved keys are never sent to an address they were not entered for.
    def saved_keys_for_new_endpoint?
      @storage_configuration.persisted? && @storage_configuration.endpoint_changed? &&
        !(wizard_storage_params.key?(:access_key_id) && wizard_storage_params.key?(:secret_access_key))
    end

    def test_and_activate_storage
      result = ::BetterTogether::Storage::ConnectionTest.new(@storage_configuration).call
      unless result.ok?
        # The saved settings themselves failed, so their earlier pass no longer holds.
        @storage_configuration.record_health!(result) if @storage_configuration.persisted? && !@storage_configuration.changed?
        @connection_failure = result.message
        return render_storage_step
      end

      @storage_configuration.save!
      @storage_configuration.record_health!(result)
      activate_wizard_storage
    end

    def activate_wizard_storage
      @platform.update!(storage_configuration_id: @storage_configuration.id)
      forget_cached_service
      ::BetterTogether::StorageResolver.new(@platform.reload).register!
      complete_current_step
    end

    # A corrected key or bucket is used at once by this process; others refresh within the registry's period.
    def forget_cached_service
      services = ActiveStorage::Blob.services
      services.forget(@storage_configuration.storage_key) if services.respond_to?(:forget)
    end

    def keep_default_storage
      authorize @storage_configuration, :provision?
      # The configuration row is kept: files already stored in it are still read through it.
      @platform.update!(storage_configuration_id: nil)
      complete_current_step
    end

    # Going back and submitting again changes the choice without completing the step a second time.
    def complete_current_step
      mark_current_step_as_completed unless wizard.wizard_steps.exists?(identifier: wizard_step_definition_identifier, completed: true)
      wizard.reload
      determine_wizard_outcome
    end

    def seed_import_step_path
      new_platform_setup_step_seed_import_path(platform_id: @platform.to_param)
    end

    def stage_seed_import
      reason = storage_rejection || ::BetterTogether::Seeds::PacketStore.rejection_for(params[:packet])
      return reject_seed_import(reason) if reason

      replace_seed_import
      redirect_to seed_import_step_path
    end

    # An import must not fill storage that has not proved it can be written and read.
    def storage_rejection
      configuration = @platform.active_storage_configuration
      return unless configuration && configuration.health_status != 'ok'

      t('better_together.new_platform_setup_steps.storage_not_tested')
    end

    # A running import is left alone; anything else is replaced, once the new upload is safely stored.
    def replace_seed_import
      return if current_seed_import&.live?

      import = ::BetterTogether::Seeds::PacketStore.store!(@platform, params[:packet])
      ::BetterTogether::Seeds::PreviewJob.perform_later(import.id) if keep_seed_import?(import)
    end

    # Holds the platform lock, as confirm does: an import confirmed while this one was uploading keeps going.
    def keep_seed_import?(import)
      @platform.with_lock(SEED_IMPORT_LOCK) do
        others = ::BetterTogether::SeedImport.for_platform(@platform).where.not(id: import.id).to_a
        if others.any? { |other| (other.queued? || other.planting?) && other.live? }
          import.cancel!
          next false
        end

        replace_seed_imports(others, before: import)
        true
      end
    end

    # Cancels earlier unfinished imports and retries any archive an earlier delete left behind.
    def replace_seed_imports(others, before:)
      others.each do |other|
        if other.completed? || other.cancelled?
          other.discard_archive!
        elsif other.created_at < before.created_at && !other.running?
          other.cancel!
        end
      end
    end

    def queue_shown_seed_import
      @platform.with_lock(SEED_IMPORT_LOCK) do
        import = shown_seed_import
        next unless import&.ready_to_plant?

        authorize import, :update?
        import.update!(status: 'queued', confirmer: helpers.current_person)
        import
      end
    end

    # Moving on without importing drops whatever was staged, so no archive is left behind.
    def skip_seed_import
      import = current_seed_import
      if import && !import.completed? && !import.live?
        authorize import, :destroy?
        import.cancel!
      end
      ::BetterTogether::SeedImport.for_platform(@platform).uploading.each(&:cancel!)
      discard_leftover_archives
      finish_seed_import_step
    end

    # Archives an earlier delete failed to remove.
    def discard_leftover_archives
      ::BetterTogether::SeedImport.for_platform(@platform).where(status: %w[completed cancelled])
                                  .where.not(storage_key: nil).each(&:discard_archive!)
    end

    # The import the page was showing; nil when another upload has replaced it since.
    def shown_seed_import
      import = current_seed_import
      return import if import && import.id == params[:import_id]

      flash[:alert] = t('better_together.new_platform_setup_steps.seed_import_changed') if import
      nil
    end

    def reject_seed_import(reason)
      @seed_import_error = reason
      load_seed_import_state
      render wizard_step_definition.template, status: :unprocessable_entity
    end

    def current_seed_import
      ::BetterTogether::SeedImport.current_for(@platform)
    end

    def load_seed_import_state
      @platform = target_platform
      @seed_import = current_seed_import
      @open_upload = ::BetterTogether::SeedImport.open_upload_for(@platform)
      allow_upload_origin
    end

    def finish_seed_import_step
      mark_current_step_as_completed
      wizard.reload
      determine_wizard_outcome
    end

    # The wizard stored its finishing address before the platform had its real name and slug.
    def adopt_platform_identity
      ::BetterTogether::DraftPlatformIdentity.call(@platform)
      wizard.update!(success_path: platform_path(@platform, locale: I18n.locale))
    end

    def target_platform
      @target_platform ||= find_target_platform
    end

    # The address keeps the slug written when the platform was named, which may have been in another locale.
    def find_target_platform
      ::BetterTogether::Platform.friendly.find(params[:platform_id])
    rescue ActiveRecord::RecordNotFound
      ids = Mobility::Backends::ActiveRecord::KeyValue::StringTranslation
            .where(translatable_type: ::BetterTogether::Platform.name, key: 'slug', value: params[:platform_id],
                   locale: I18n.available_locales)
            .distinct.pluck(:translatable_id)
      raise unless ids.one?

      ::BetterTogether::Platform.find(ids.first)
    end

    def wizard
      @wizard ||= ::BetterTogether::Wizard.for_platform(target_platform)
                                          .find_by(identifier: ::BetterTogether::NewPlatformSetupWizardBuilder::IDENTIFIER)
    end

    def wizard_step_path(step_definition, _wizard = nil)
      public_send("new_platform_setup_step_#{step_definition.identifier}_path", platform_id: target_platform.to_param)
    end

    def platform_identity_params
      params.require(:platform).permit(:name, :description, :host_url, :time_zone, :privacy)
    end

    # primary_flag is deliberately not permitted here — the platform's primary
    # domain is already synced from host_url (Platform#sync_primary_platform_domain!);
    # this step only ever adds a non-primary alias. active isn't exposed either —
    # it defaults true at the DB level, which is correct for a newly-added alias.
    def domain_params
      params.fetch(:platform_domain, {}).permit(:hostname, :share_domain)
    end

    def host_apex_hostname
      ::BetterTogether::Platform.find_by(host: true)&.primary_platform_domain&.hostname
    end

    def steward_params
      params.require(:user).permit(
        :email, :password, :password_confirmation,
        person_attributes: %i[identifier name description]
      )
    end

    def invite_member_params
      params.fetch(:platform_invitation, {}).permit(:invitee_email)
    end

    # Attribute invitations to the new steward (primary_community's creator),
    # falling back to the acting manager if that's ever unset.
    def invitation_inviter
      target_platform.primary_community.creator || helpers.current_person
    end

    def default_community_role
      ::BetterTogether::Role.find_default('community_member', platform: target_platform)
    end

    # Reuses PlatformPolicy#create? rather than #update? deliberately: nobody
    # holds a PersonPlatformMembership on the draft platform yet (the steward
    # step hasn't run), so per-platform-scoped #update? would reject even the
    # person who legitimately started the run. Provisioning must be
    # continuable only by the same class of person who could have kicked it
    # off via NewPlatformSetupController#start, i.e. the same check.
    def authorize_target_platform
      authorize target_platform, :create?, policy_class: ::BetterTogether::PlatformPolicy
    rescue Pundit::NotAuthorizedError
      render_not_found
    end

    # A completed new_platform_setup run cannot be re-entered or re-submitted
    # for the same platform — mirrors SetupWizardStepsController's
    # ensure_setup_wizard_incomplete guard, scoped per-platform instead of
    # globally, since each platform has its own Wizard row.
    def ensure_wizard_incomplete
      return unless wizard&.completed?

      redirect_to platform_path(target_platform, locale: I18n.locale),
                  alert: t('better_together.new_platform_setup_steps.already_completed')
    end
  end
end
