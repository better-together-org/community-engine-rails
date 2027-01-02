# frozen_string_literal: true

module BetterTogether
  # Handles OAuth authentication callbacks from external providers (GitHub, Facebook, etc.).
  # Creates or updates PersonPlatformIntegration records and signs in users.
  # Enforces required agreement acceptance before allowing authenticated access.
  # rubocop:disable-next Metrics/ClassLength
  class OmniauthCallbacksController < Devise::OmniauthCallbacksController
    include InvitationSessionManagement

    # CSRF protection handled by omniauth-rails_csrf_protection gem
    # which integrates OmniAuth with Rails' authenticity token system

    # Allow already-signed-in users to connect OAuth accounts
    skip_before_action :authenticate_user!, raise: false

    before_action :set_person_platform_integration, except: [:failure]
    before_action :load_all_invitations_from_session, except: [:failure]
    before_action :check_invitation_requirement, except: [:failure]
    before_action :track_existing_user_state, except: [:failure]
    before_action :set_user, except: [:failure]
    # The issuer picked at the request phase is single-use
    after_action -> { session.delete(BetterTogether::OmniauthPlatformGate::SESSION_KEY) }, except: [:failure]

    attr_reader :person_platform_integration, :user

    # def facebook
    #   handle_auth "Facebook"
    # end

    # One callback action per catalog provider (Devise routes /users/auth/<key>/callback to it).
    BetterTogether::IdentityProviders.each do |provider|
      define_method(provider.key) { handle_auth provider.kind }
    end

    private

    # rubocop:todo Lint/CopDirectiveSyntax
    def handle_auth(kind) # rubocop:todo Metrics/AbcSize, Metrics/MethodLength, Lint/CopDirectiveSyntax, Metrics/MethodLength
      # rubocop:enable Lint/CopDirectiveSyntax
      # If set_user before_action already redirected (e.g., due to ArgumentError), stop here
      return if performed?

      # Check if user is signed in (current_user is available in action method, not before_action)
      signed_in_user = current_user

      if user.present?
        # Complete user onboarding (community membership + invitations) FIRST
        complete_oauth_user_onboarding(user) if user.person.present?

        # Redirect based on agreements status and whether user is new/existing
        redirect_after_oauth(user, kind)
      elsif signed_in_user.present?
        # User was signed in but from_omniauth returned nil (integration failed to save)
        flash[:alert] = t('better_together.person_platform_integrations.create.failure',
                          provider: kind,
                          default: "Failed to connect #{kind} account. Please try again.")
        redirect_to better_together.settings_path(locale: I18n.locale, anchor: 'integrations'),
                    allow_other_host: false
      else
        reason = auth.present? ? "#{auth.info.email} is not authorized" : 'authentication failed'
        flash[:alert] = t('devise_omniauth_callbacks.failure', kind:, reason:)
        redirect_to new_user_registration_path
      end
    end

    # Redirect user after OAuth based on agreements status
    # @param user [User] the user to redirect
    # @param kind [String] OAuth provider name (e.g., 'Github')
    # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
    def redirect_after_oauth(user, kind)
      return unless user.present?
      return redirect_unconfirmed_oauth_signup if !user.confirmed? && !@was_signed_in

      if ENV['DEBUG_OAUTH']
        Rails.logger.debug "[OAUTH DEBUG] User: #{user.email}"
        Rails.logger.debug "[OAUTH DEBUG] Person present: #{user.person.present?}"
        Rails.logger.debug "[OAUTH DEBUG] Unaccepted agreements: #{user.person&.unaccepted_required_agreements?}"
        Rails.logger.debug "[OAUTH DEBUG] Existing user connecting: #{existing_user_connecting_oauth?}"
      end

      # Check for unaccepted required agreements
      if user.person.present? && user.person.unaccepted_required_agreements?
        Rails.logger.debug '[OAUTH DEBUG] Redirecting to agreements (has unaccepted)' if ENV['DEBUG_OAUTH']
        # User has unaccepted agreements - redirect to agreements page
        handle_unaccepted_agreements(user)
      elsif existing_user_connecting_oauth?
        Rails.logger.debug '[OAUTH DEBUG] Redirecting to settings (existing user connecting)' if ENV['DEBUG_OAUTH']
        # Determine success message based on context
        if is_navigational_format?
          flash[:success] = t('better_together.person_platform_integrations.create.success',
                              provider: kind)
        end
        # User was already signed in before OAuth - just redirect to settings integrations tab
        # (User is already authenticated, so no need to sign in again)
        redirect_to better_together.settings_path(locale: I18n.locale, anchor: 'integrations'),
                    allow_other_host: false
      else
        Rails.logger.debug '[OAUTH DEBUG] New OAuth signup - signing in and redirecting' if ENV['DEBUG_OAUTH']
        # New OAuth signup - complete sign-in
        flash[:success] = t 'devise_omniauth_callbacks.success', kind: kind if is_navigational_format?
        note_provider_second_factor(user)
        sign_in user, event: :authentication
        redirect_to after_sign_in_path_for(user), allow_other_host: false
      end
    end

    # Provider did not verify the email: Devise already sent its confirmation email, so no session is started
    def redirect_unconfirmed_oauth_signup
      flash[:notice] = t('devise.registrations.signed_up_but_unconfirmed') if is_navigational_format?
      redirect_to new_user_session_path(locale: I18n.locale), allow_other_host: false
    end

    # Handle redirect when user has unaccepted agreements
    # @param user [User] the user with unaccepted agreements
    # rubocop:disable-next Metrics/AbcSize
    def handle_unaccepted_agreements(user)
      if @was_signed_in
        Rails.logger.debug '[OAUTH DEBUG] User was already signed in - NOT signing in again' if ENV['DEBUG_OAUTH']
        # User was already signed in before OAuth callback - don't sign in again
        # (They were connecting an additional OAuth account to their existing authenticated session)
      else
        Rails.logger.debug '[OAUTH DEBUG] User not signed in - signing in before agreements redirect' if ENV['DEBUG_OAUTH']
        # User wasn't signed in (either new OAuth signup OR existing user using OAuth to authenticate)
        # Sign them in and redirect to agreements
        note_provider_second_factor(user)
        sign_in user
        store_location_for(:user, after_sign_in_path_for(user))
      end
      flash[:alert] = t('better_together.agreements.status.acceptance_required')
      redirect_to better_together.agreements_status_path(locale: I18n.locale)
    end

    # Complete onboarding for OAuth users (community membership + invitations)
    def complete_oauth_user_onboarding(user)
      # A trusted domain (no invitation) grants its role and writes the audit entry before the default fallback
      record_trusted_domain_grant(user)

      # Everyone holds the baseline platform membership; then the community one
      ensure_baseline_platform_membership(user)
      ensure_community_membership(user)

      # Invitations are consumed only once the address is confirmed: an unverified provider email
      # must not spend an invitation or grant its role.
      return unless user.confirmed?

      # Process any pending invitations (may update role/membership)
      handle_all_invitations(user)
    end

    # A provider trusted for this, whose ID token says it asked for a second factor, is not asked again here.
    def note_provider_second_factor(user)
      return unless identity_credentials&.trust_mfa && provider_methods.include?('mfa')

      request.env[SecondFactorGate::ENV_PASSED] = user.id
      request.env[BetterTogether::Oidc::METHODS_ENV] = %w[mfa]
    end

    # Only the ID token counts (the strategy has verified it); raw_info also carries userinfo.
    def provider_methods
      token = auth&.dig('credentials', 'id_token')
      token.present? ? Array(JSON::JWT.decode(token, :skip_verification)['amr']) : []
    rescue JSON::JWT::Exception
      []
    end

    # The platform's trusted domain covering this provider-verified email, if any (never for unverified emails)
    def oauth_trusted_domain
      return @oauth_trusted_domain if defined?(@oauth_trusted_domain)

      @oauth_trusted_domain = find_oauth_trusted_domain
    end

    def find_oauth_trusted_domain
      return nil if auth.blank?

      ::BetterTogether.user_class.trusted_domain_for_oauth(
        auth:, platform: trusted_domain_platform,
        trust_verified_email: identity_credentials&.trust_verified_email || false
      )
    end

    def trusted_domain_platform
      local_platform || helpers.host_platform
    end

    # Audit entry when the trusted domain, not an invitation, gave this person access
    def record_trusted_domain_grant(user)
      return if @was_signed_in || valid_invitation_in_session? || oauth_trusted_domain.blank?

      BetterTogether::TrustedDomains::Grant.call(
        trusted_domain: oauth_trusted_domain, person: user.person, via: 'oauth',
        created_account: !@user_existed_before_oauth
      )
    end

    # Ensure OAuth user has the baseline platform membership on the platform the account belongs to.
    # Provider-verified sign-ins are confirmed accounts, so it is active.
    def ensure_baseline_platform_membership(user)
      BetterTogether::BaselinePlatformMembership.call(
        person: user.person, platform: user.platform || helpers.host_platform,
        status: user.confirmed? ? 'active' : 'pending'
      )
    rescue ActiveRecord::RecordInvalid => e
      Rails.logger.error "Failed to create baseline platform membership for OAuth user: #{e.message}"
    end

    # Ensure OAuth user has community membership
    # Mirrors setup_community_membership from RegistrationsController
    def ensure_community_membership(user)
      person = user.person
      return unless person.present?

      # Determine role from invitations if present
      community_role = determine_community_role_from_invitations

      helpers.host_community.person_community_memberships.find_or_create_by!(
        member: person
      ) do |membership|
        membership.role = community_role
        membership.status = oauth_membership_status
      end
    rescue ActiveRecord::RecordInvalid => e
      Rails.logger.error "Failed to create community membership for OAuth user: #{e.message}"
      # Don't raise - allow sign-in to proceed even if membership creation fails
    end

    # Same rule as email registration: invitations activate immediately, otherwise the platform's
    # membership-request setting decides between pending (needs approval) and active.
    def oauth_membership_status
      return 'active' if valid_invitation_in_session?
      return 'pending' if helpers.host_platform&.membership_requests_enabled_for?(helpers.host_community)

      'active'
    end

    # Prevent OAuth signup when platform requires invitation
    # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength, Metrics/PerceivedComplexity
    def check_invitation_requirement
      return unless new_oauth_signup_attempt?
      return unless helpers.host_platform&.requires_invitation?
      return if valid_invitation_in_session?
      return if oauth_trusted_domain.present?

      flash[:alert] = t('devise.omniauth_callbacks.invitation_required')
      redirect_to new_user_session_path(locale: I18n.locale),
                  allow_other_host: false
    end

    # Detect if this is a new user signup vs existing user OAuth connection
    # @return [Boolean] true if new signup, false if existing user or returning OAuth user
    # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
    def new_oauth_signup_attempt?
      return false if current_user.present? # Signed-in user connecting OAuth
      return false if person_platform_integration&.persisted? # Returning OAuth user with existing integration

      # Check if user exists by email
      email = auth&.dig('info', 'email')
      return false if email.blank?

      # If user is not signed in and trying to connect OAuth (whether new or existing email),
      # treat as new signup attempt requiring invitation validation
      true
    end

    # Check if there's a valid, unexpired invitation in the session
    # @return [Boolean] true if valid invitation exists
    def valid_invitation_in_session?
      @platform_invitation.present? ||
        @community_invitation.present? ||
        @event_invitation.present?
    end

    # Track if user existed before OAuth callback to determine signup vs connection
    def track_existing_user_state
      return unless auth.present?

      @was_signed_in = user_signed_in?
      @user_existed_before_oauth = ::BetterTogether.user_class.exists?(email: auth.dig('info', 'email'))
    end

    # Determines if this OAuth callback is for a user who was ALREADY SIGNED IN
    # before the callback (meaning they're connecting an additional OAuth account)
    # vs someone using OAuth to authenticate (new signup OR existing user logging in)
    # @return [Boolean] true if user was already signed in, false if using OAuth for authentication
    def existing_user_connecting_oauth?
      if ENV['DEBUG_OAUTH']
        Rails.logger.debug "[OAUTH DEBUG] @was_signed_in: #{@was_signed_in}"
        Rails.logger.debug "[OAUTH DEBUG] @user_existed_before_oauth: #{@user_existed_before_oauth}"
        Rails.logger.debug "[OAUTH DEBUG] integration persisted: #{person_platform_integration&.persisted?}"
      end

      # User was already signed in before OAuth callback = connecting OAuth to existing account
      # They should remain signed in and we redirect to settings (no need to sign in again)
      @was_signed_in == true
    end

    def auth
      request.env['omniauth.auth']
    end

    def set_person_platform_integration
      return unless auth.present?

      scope = BetterTogether::PersonPlatformIntegration.where(provider: auth.provider, uid: auth.uid, local_platform:)
      # A uid (OIDC `sub`) is unique only within its issuer, so issuer-based identities are keyed to it too.
      scope = scope.where(platform: identity_credentials.identity_platform) if identity_credentials&.identity_platform
      @person_platform_integration = scope.first
    end

    # The configuration this sign-in used (the chosen issuer for OpenID Connect), resolved from the request.
    def identity_credentials
      return @identity_credentials if defined?(@identity_credentials)

      @identity_credentials = BetterTogether::IdentityProviderCredentials.resolve(
        auth.provider, domain: BetterTogether::OmniauthFullHost.domain_for(request.env),
                       provider_id: request.env[BetterTogether::OmniauthPlatformGate::ENV_KEY]
      )
    end

    # The platform this sign-in is for, from the requested domain (the same domain the provider gate checked).
    def membership_platform
      local_platform || ::Current.platform
    end

    def local_platform
      @local_platform ||= BetterTogether::OmniauthFullHost.domain_for(request.env)&.platform
    end

    # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength
    def set_user
      return unless auth.present?

      # Gather invitations from session to pass to from_omniauth
      invitations = {
        platform: @platform_invitation,
        community: @community_invitation,
        event: @event_invitation
      }.compact

      @user = ::BetterTogether.user_class.from_omniauth(
        person_platform_integration:,
        auth:,
        current_user:,
        invitations:,
        local_platform:,
        membership_platform:,
        identity_platform: identity_credentials&.identity_platform,
        trust_verified_email: identity_credentials&.trust_verified_email || false
      )
    rescue ArgumentError => e
      # Handle OAuth validation errors (missing email, account already linked, etc.)
      @user = nil # Ensure user is nil so handle_auth doesn't process
      flash[:alert] = e.message

      # Redirect based on whether user is signed in or not
      redirect_path = if current_user.present?
                        better_together.settings_path(locale: I18n.locale, anchor: 'integrations')
                      else
                        new_user_registration_path
                      end

      redirect_to redirect_path, allow_other_host: false
    end

    # def github
    #   @user = ::BetterTogether.user_class.from_omniauth(request.env['omniauth.auth'])
    #   if @user.persisted?
    #     sign_in_and_redirect @user
    #     set_flash_message(:notice, :success, kind: 'Github') if is_navigational_format?
    #   else
    #     flash[:error] = 'There was a problem signing you in through Github. Please register or try signing in later.'
    #     redirect_to new_user_registration_url
    #   end
    # end

    def failure
      flash[:error] = 'There was a problem signing you in. Please register or try signing in later.'
      redirect_to helpers.base_url
    end

    def after_omniauth_failure_path_for(_scope)
      new_user_session_path(locale: I18n.locale)
    end
  end
end
