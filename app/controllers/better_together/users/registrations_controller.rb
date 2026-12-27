# frozen_string_literal: true

module BetterTogether
  module Users
    # Override default Devise registrations controller
    class RegistrationsController < ::Devise::RegistrationsController # rubocop:todo Metrics/ClassLength
      include BotProtectedSubmissions
      include DeviseLocales
      include InvitationSessionManagement

      skip_before_action :check_platform_privacy
      before_action :configure_permitted_parameters
      # Process invitation code parameters before loading from session
      # rubocop:todo Metrics/PerceivedComplexity
      # rubocop:todo Metrics/MethodLength
      # rubocop:todo Metrics/AbcSize
      # rubocop:todo-next Lint/CopDirectiveSyntax
      before_action :process_invitation_code_parameters, only: %i[new create]
      # rubocop:enable Metrics/AbcSize
      # rubocop:enable Metrics/MethodLength
      # rubocop:enable Metrics/PerceivedComplexity
      # rubocop:todo Metrics/PerceivedComplexity
      # rubocop:todo Metrics/AbcSize
      # rubocop:todo-next Lint/CopDirectiveSyntax
      before_action :set_required_agreements, only: %i[new create]
      # rubocop:enable Metrics/AbcSize
      # rubocop:enable Metrics/PerceivedComplexity
      before_action :load_all_invitations_from_session, only: %i[new create]
      before_action :check_invitation_requirement, only: [:create]
      before_action :configure_account_update_params, only: [:update]
      before_action :load_person_deletion_requests, only: %i[edit update]

      # PUT /resource
      # We need to use a copy of the resource because we don't want to change
      # the current user in place.
      def update # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
        self.resource = resource_class.to_adapter.get!(send(:"current_#{resource_name}").to_key)
        prev_unconfirmed_email = resource.unconfirmed_email if resource.respond_to?(:unconfirmed_email)

        resource_updated = update_resource(resource, account_update_params)
        yield resource if block_given?
        if resource_updated
          # Re-fetch resource from DB to get correct class (in case OauthUser -> User conversion)
          # reload() doesn't change class in STI, so we need to fetch fresh from DB
          self.resource = resource_class.find(resource.id)

          set_flash_message_for_update(resource, prev_unconfirmed_email)

          # If password was changed and user type converted, force session refresh
          # Sign out and back in to ensure session uses correct User class
          if sign_in_after_change_password?
            proof = session[SecondFactorGate::PASSED]
            methods = session[BetterTogether::Oidc::METHODS]
            sign_out(resource)
            # The same person in the same browser: their second factor is not asked for again.
            session[SecondFactorGate::PASSED] = proof if proof
            sign_in(resource, scope: resource_name)
            session[BetterTogether::Oidc::METHODS] = methods if methods
          end

          respond_to do |format|
            format.html { respond_with resource, location: after_update_path_for(resource) }
            format.turbo_stream do
              flash.now[:notice] = I18n.t('devise.registrations.updated')
              render turbo_stream: [
                turbo_stream.replace(
                  'flash_messages',
                  partial: 'layouts/better_together/flash_messages',
                  locals: { flash: }
                ),
                turbo_stream.replace(
                  'account-settings',
                  partial: 'devise/registrations/edit_form'
                )
              ]
            end
          end
        else
          clean_up_passwords resource
          set_minimum_password_length

          respond_to do |format|
            format.html { respond_with resource, location: after_update_path_for(resource) }
            format.turbo_stream do
              render turbo_stream: [
                turbo_stream.replace('form_errors', partial: 'layouts/better_together/errors',
                                                    locals: { object: resource }),
                turbo_stream.replace(
                  'account-settings',
                  partial: 'devise/registrations/edit_form'
                )
              ]
            end
          end
        end
      end

      def new
        super do |user|
          setup_user_from_invitations(user)
          user.build_person unless user.person
        end
      end

      def create # rubocop:todo Metrics/MethodLength, Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
        unless agreements_accepted?
          handle_agreements_not_accepted
          return
        end

        build_resource(sign_up_params)

        unless bot_protected_submission_valid?(form_id: :registration, resource:)
          respond_with resource
          return
        end

        # Validate captcha if enabled by host application
        unless validate_captcha_if_enabled?
          handle_captcha_validation_failure(resource)
          return
        end

        # Use transaction for all user creation and associated records
        ActiveRecord::Base.transaction do
          # Call Devise's default create behavior
          super

          # Handle post-registration setup if user was created successfully
          if resource.persisted? && resource.errors.empty?
            handle_user_creation(resource)
          elsif resource.persisted?
            # User was created but has errors - rollback to maintain consistency
            raise ActiveRecord::Rollback
          end
        end
      rescue ActiveRecord::RecordInvalid, ActiveRecord::InvalidForeignKey => e
        # Clean up and show user-friendly error
        Rails.logger.error "Registration failed: #{e.message}"
        build_resource(sign_up_params) if resource.nil?
        resource&.errors&.add(:base, 'Registration could not be completed. Please try again.')
        respond_with resource
      end

      def destroy
        if current_user.person.last_platform_steward?
          return redirect_to new_platform_deletion_request_path(locale: I18n.locale),
                             notice: I18n.t('better_together.platform_deletion_requests.redirected'),
                             status: :see_other
        end

        active_request = find_or_create_deletion_request

        redirect_to edit_user_registration_path(locale: I18n.locale),
                    notice: deletion_request_notice(active_request),
                    status: :see_other
      end

      protected

      def account_update_params
        devise_parameter_sanitizer.sanitize(:account_update)
      end

      def configure_account_update_params
        devise_parameter_sanitizer.permit(:account_update,
                                          keys: %i[email password password_confirmation current_password])
      end

      def configure_permitted_parameters
        devise_parameter_sanitizer.permit(:sign_up, keys: [{ person_attributes: %i[identifier name description] }])
      end

      def set_required_agreements
        @required_registration_agreements = BetterTogether::Agreement.registration_consent_records
        @privacy_policy_agreement = @required_registration_agreements.find { |agreement| agreement.identifier == 'privacy_policy' }
        @terms_of_service_agreement = @required_registration_agreements.find do |agreement|
          agreement.identifier == 'terms_of_service'
        end
        @code_of_conduct_agreement = @required_registration_agreements.find do |agreement|
          agreement.identifier == 'code_of_conduct'
        end
      end

      def find_or_create_deletion_request
        current_user.person.person_deletion_requests.active.first ||
          current_user.person.person_deletion_requests.create!(
            requested_at: Time.current,
            requested_reason: 'Requested from account settings'
          )
      end

      def deletion_request_notice(active_request)
        return I18n.t('better_together.settings.index.my_data.deletion_request_created') if active_request.previously_new_record?

        I18n.t(
          'better_together.settings.index.my_data.deletion_request_exists',
          default: 'Your deletion request is already pending review.'
        )
      end

      def load_person_deletion_requests
        return unless current_user&.person

        @person_deletion_requests = current_user.person.person_deletion_requests.latest_first.limit(10)
      end

      # Hook method for host applications to implement captcha validation
      # Override this method in host applications to add Turnstile or other captcha validation
      # @return [Boolean] true if captcha is valid or not enabled, false if validation fails
      def validate_captcha_if_enabled?
        # Default implementation - no captcha validation
        # Host applications should override this method to implement their captcha logic
        true
      end

      # Hook method for host applications to handle captcha validation failures
      # Override this method in host applications to customize error handling
      # @param resource [User] the user resource being created
      def handle_captcha_validation_failure(resource)
        # Default implementation - adds a generic error message
        resource.errors.add(:base, I18n.t('better_together.registrations.captcha_validation_failed',
                                          default: 'Security verification failed. Please try again.'))
        respond_with resource
      end

      def after_sign_up_path_for(resource) # rubocop:todo Metrics/CyclomaticComplexity
        # Try to get redirect path from invitations
        invitation_path = after_sign_up_path_from_invitations
        return invitation_path if invitation_path

        if is_navigational_format? && helpers.host_platform&.privacy_private?
          return better_together.new_user_session_path
        end

        super
      end

      def handle_agreements_not_accepted
        build_resource(sign_up_params)
        resource.errors.add(:base, I18n.t('devise.registrations.new.agreements_required'))
        respond_with resource
      end

      def handle_user_creation(user)
        # Ensure person exists - either update existing from invitation or create new
        return unless ensure_person_exists?(user)

        # Reload user to ensure all nested attributes and associations are properly loaded
        user.reload
        person = user.person

        unless person&.persisted?
          Rails.logger.error "Person not found or not persisted for user #{user.id}"
          return
        end

        setup_community_membership(user, person)
        record_trusted_registration(user)
        handle_all_invitations(user)
        setup_baseline_platform_membership(user, person)
        create_agreement_participants(person)
      end

      # Runs after the invitations, so an invited person keeps the active membership the invitation made.
      # Pending until the address is confirmed; confirming activates it.
      def setup_baseline_platform_membership(user, person)
        BetterTogether::BaselinePlatformMembership.call(
          person:, platform: user.platform || helpers.host_platform,
          status: user.confirmed? ? 'active' : 'pending'
        )
      end

      def ensure_person_exists?(user)
        # If user already has a person (from invitation with existing user), keep it as-is
        if user.person.present? && person_comes_from_invitation?(user)
          Rails.logger.info "Using existing person from invitation: #{user.person.identifier}"
          return true
        elsif user.person.present?
          # Person exists but not from invitation - update with form params
          return update_person_from_invitation_params?(user, person_params)
        end

        # Otherwise, set up person for user (either from invitation or create new)
        setup_person_for_user(user)
        true
      end

      def person_comes_from_invitation?(user)
        # Check if the current person is the invitee from any invitation type
        [@community_invitation, @event_invitation, @platform_invitation].any? do |invitation|
          invitation&.invitee == user.person
        end
      end

      def setup_person_for_user(user)
        # Check all invitation types for existing invitee
        invitation = [@event_invitation, @community_invitation, @platform_invitation].find { |inv| inv&.invitee.present? }

        return update_existing_person_from_invitation(user, invitation) if invitation

        create_new_person_for_user(user)
      end

      def update_existing_person_from_invitation(user, invitation)
        user.person = invitation.invitee
        return if user.person.update(person_params)

        Rails.logger.error "Failed to update person from invitation: #{user.person.errors.full_messages}"
        user.errors.add(:person, 'Could not update person information')
      end

      def create_new_person_for_user(user) # rubocop:todo Metrics/AbcSize
        if person_params.empty?
          Rails.logger.error 'Person params are empty, cannot build person'
          user.errors.add(:person, 'Person information is required')
          return
        end

        user.build_person(person_params)
        return unless save_person?(user, validate: true)

        # Save person identification
        person_identification = user.person_identification
        return if person_identification&.save

        Rails.logger.error "Failed to save person identification: #{person_identification&.errors&.full_messages}"
        user.errors.add(:person, 'Could not link person to user')
      end

      def save_person?(user, validate: true)
        return true if user.person.save(validate: validate)

        Rails.logger.error "Failed to save person: #{user.person.errors.full_messages}"
        user.errors.add(:person, 'Could not save person information')
        false
      end

      def setup_community_membership(user, person_param = nil) # rubocop:todo Metrics/MethodLength, Metrics/AbcSize, Metrics/CyclomaticComplexity
        person = person_param || user.person
        community_role, desired_status = registration_membership_role_and_status

        begin
          membership = helpers.host_community.person_community_memberships.find_or_initialize_by(
            member: person,
            role: community_role
          )

          membership.status = desired_status if membership.new_record? || (membership.status == 'pending' && desired_status == 'active')
          membership.save! if membership.new_record? || membership.changed?
        rescue ActiveRecord::InvalidForeignKey => e
          Rails.logger.error "Foreign key violation creating community membership: #{e.message}"
          raise e
        rescue StandardError => e
          Rails.logger.error "Unexpected error creating community membership: #{e.message}"
          raise e
        end
      end

      # A typed, unconfirmed trusted-domain address holds the domain role pending until the address is confirmed.
      def registration_membership_role_and_status
        return [trusted_registration_domain.role, 'pending'] if trusted_registration_domain.present?

        [determine_community_role_from_invitations, registration_community_membership_status]
      end

      # The trusted domain covering the typed address when no invitation is in play; nil otherwise.
      def trusted_registration_domain
        return @trusted_registration_domain if defined?(@trusted_registration_domain)

        @trusted_registration_domain =
          if valid_invitation_in_session?
            nil
          else
            BetterTogether::PlatformTrustedDomain.lookup(platform: helpers.host_platform,
                                                         email: params.dig(:user, :email))
          end
      end

      def record_trusted_registration(user)
        return if trusted_registration_domain.blank?

        BetterTogether::TrustedDomainEvent.create!(
          platform: trusted_registration_domain.platform, platform_trusted_domain: trusted_registration_domain,
          subject: user.person, event_type: 'account_created', via: 'password_registration',
          domain: trusted_registration_domain.domain, role_identifier: trusted_registration_domain.role.identifier,
          details: { email_verified: false }
        )
      end

      def registration_community_membership_status
        return 'active' if [@community_invitation, @event_invitation, @platform_invitation].any?(&:present?)

        return 'pending' if helpers.host_platform&.membership_requests_enabled_for?(helpers.host_community)

        'active'
      end

      def after_inactive_sign_up_path_for(resource)
        if is_navigational_format? && helpers.host_platform&.privacy_private?
          return better_together.new_user_session_path
        end

        super
      end

      def after_update_path_for(_resource)
        better_together.edit_user_registration_path
      end

      def person_params
        return {} unless params[:user] && params[:user][:person_attributes]

        params.require(:user).require(:person_attributes).permit(%i[identifier name description])
      rescue ActionController::ParameterMissing => e
        Rails.logger.error "Missing person parameters: #{e.message}"
        {}
      end

      def agreements_accepted?
        set_required_agreements if @required_registration_agreements.nil?

        @required_registration_agreements.all? do |agreement|
          params[helpers.agreement_acceptance_param_name(agreement)] == '1'
        end
      end

      # Process invitation_code parameter and store in session if present
      def process_invitation_code_parameters
        return unless params[:invitation_code].present?

        # Find the invitation by token
        invitation = find_invitation_by_token(params[:invitation_code])
        unless invitation
          clear_all_invitation_session_data
          return
        end

        # Determine invitation type and store both in session and instance variables
        invitation_type = determine_invitation_type(invitation)
        unless invitation_type
          clear_all_invitation_session_data
          return
        end

        store_invitation_token_in_session(invitation, invitation_type)
        # Also directly set the instance variable for immediate use
        store_invitation_instance(invitation_type, invitation)
      end

      def clear_all_invitation_session_data
        %i[community event platform].each { |type| clear_invitation_session_data(type) }
      end

      def find_invitation_by_token(*args)
        return find_typed_invitation_by_token(*args) if args.length == 2

        token = args.first
        find_pending_invitation_by_token(token)
      end

      def find_typed_invitation_by_token(invitation_type, token)
        invitation_class = invitation_class_for_type(invitation_type)
        invitation_class.redeemable_on(Current.platform).pending.not_expired.find_by(token: token)
      end

      def find_pending_invitation_by_token(token)
        [
          BetterTogether::PlatformInvitation.redeemable_on(Current.platform).pending.not_expired,
          BetterTogether::CommunityInvitation.redeemable_on(Current.platform).pending.not_expired,
          BetterTogether::EventInvitation.redeemable_on(Current.platform).pending.not_expired
        ].lazy.map { |scope| scope.find_by(token: token) }.find(&:present?)
      end

      # Check if platform requires invitation and if valid invitation exists
      def check_invitation_requirement # rubocop:todo Metrics/CyclomaticComplexity, Metrics/AbcSize, Metrics/MethodLength, Metrics/PerceivedComplexity
        return unless helpers.host_platform&.requires_invitation?
        # An address on a trusted domain may create an account (unconfirmed) without an invitation
        return if trusted_registration_domain.present?

        # If invitation code was provided but no valid session invitation exists, it's invalid
        if params[:invitation_code].present? && !valid_invitation_in_session?
          @user = resource_class.new(sign_up_params)
          @resource = @user # Devise looks for @resource
          @user.build_person unless @user.person
          @minimum_password_length = resource_class.password_length.min if resource_class.respond_to?(:password_length)
          @user.errors.add(:base, I18n.t('better_together.registrations.invalid_invitation'))
          render :new, status: :unprocessable_entity and return
        end

        # Check if any valid invitation exists in session
        return if valid_invitation_in_session?

        # No invitation code provided at all
        @user = resource_class.new(sign_up_params)
        @resource = @user # Devise looks for @resource
        @user.build_person unless @user.person
        @minimum_password_length = resource_class.password_length.min if resource_class.respond_to?(:password_length)
        @user.errors.add(:base, I18n.t('better_together.registrations.invitation_required'))
        render :new, status: :unprocessable_entity
      end

      # Determine the invitation type from the invitation class
      def determine_invitation_type(invitation)
        case invitation
        when BetterTogether::CommunityInvitation
          :community
        when BetterTogether::EventInvitation
          :event
        when BetterTogether::PlatformInvitation
          :platform
        end
      end

      def create_agreement_participants(person)
        unless person&.persisted?
          Rails.logger.error 'Cannot create agreement participants - person not persisted'
          return
        end

        set_required_agreements if @required_registration_agreements.nil?

        @required_registration_agreements.each do |agreement|
          record_sign_up_agreement_acceptance(agreement, person)
        end
      end

      def record_sign_up_agreement_acceptance(agreement, person)
        BetterTogether::AgreementAcceptanceRecorder.record!(
          agreement: agreement,
          participant: person,
          acceptance_method: :sign_up,
          accepted_at: Time.current,
          context: { request:, flow: 'registration' }
        )
      end
    end
  end
end
