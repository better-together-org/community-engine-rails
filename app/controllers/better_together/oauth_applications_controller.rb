# frozen_string_literal: true

module BetterTogether
  # Web UI controller for managing OAuth applications.
  # Platform managers can manage all applications; owners can manage their own.
  # Reached from the host dashboard and from developer settings; links stay on the route in use.
  class OauthApplicationsController < ResourceController
    SIGN_IN_ATTRIBUTES = %i[community_id post_logout_redirect_uris].freeze
    NEW_SECRET = 'better_together_new_oauth_secret'
    helper_method :platform_manager?, :sign_in_communities, :offered_scopes,
                  :application_path, :applications_path, :new_application_path, :edit_application_path
    after_action :keep_new_secret, only: :create

    def show
      kept = session.delete(NEW_SECRET)
      @new_secret = kept['secret'] if kept && kept['id'] == @resource.id
      super
    end

    def application_path(application)
      personal_route? ? personal_oauth_application_path(application) : oauth_application_path(application)
    end

    def applications_path
      personal_route? ? personal_oauth_applications_path : oauth_applications_path
    end

    def new_application_path
      personal_route? ? new_personal_oauth_application_path : new_oauth_application_path
    end

    def edit_application_path(application)
      personal_route? ? edit_personal_oauth_application_path(application) : edit_oauth_application_path(application)
    end

    # The scopes the current person may save on this application. The model enforces the same rules.
    def offered_scopes(application)
      platform = application.platform || ::Current.platform
      owner_manages = application.owner&.platform_manager?(platform)
      # Saved trusted scopes stay listed, so saving shows the model's refusal instead of dropping them.
      refused = owner_manages ? [] : resource_class::TRUSTED_ONLY_SCOPES - saved_scopes(application)
      refused += refused_identity_scopes(application) unless identity_scopes_allowed?(application, platform)
      resource_class.available_scopes.map(&:to_s) - refused
    end

    def identity_scopes_allowed?(application, platform)
      return false if application.agent?

      [application.owner, current_user&.person].any? { |person| person&.platform_manager?(platform) }
    end

    # Identity scopes already saved may be kept, so that renaming does not drop them.
    def refused_identity_scopes(application)
      resource_class::IDENTITY_SCOPES - saved_scopes(application)
    end

    def saved_scopes(application)
      application.attribute_in_database(:scopes).to_s.split
    end

    protected

    def created_resource_url
      application_path(@resource)
    end

    def updated_resource_url
      edit_application_path(@resource)
    end

    def destroyed_resource_url
      applications_path
    end

    def resource_class
      ::BetterTogether::OauthApplication
    end

    def resource_collection
      policy_scope(resource_class).order(created_at: :desc)
    end

    # The form sends its scopes as a list; the column holds them as one string.
    def resource_params
      permitted = super
      scopes = params.dig(param_name, :scopes)
      # No scope at all would be read as every scope, so an empty choice gets the default one.
      if scopes.is_a?(Array)
        permitted[:scopes] = scopes.compact_blank.join(' ').presence || ::Doorkeeper.config.default_scopes.to_s
      end
      permitted
    end

    # Only platform managers decide who may sign in through an app and where it may send them afterwards.
    def permitted_attributes
      platform_manager? ? super + SIGN_IN_ATTRIBUTES : super
    end

    # Secrets are stored hashed, so a new one is kept for exactly one view of the application.
    def keep_new_secret
      return unless @resource&.previously_new_record? && @resource.confidential?

      session[NEW_SECRET] = { 'id' => @resource.id, 'secret' => @resource.plaintext_secret }
    end

    def platform_manager?
      current_user&.person&.platform_manager?(::Current.platform)
    end

    def sign_in_communities
      communities = BetterTogether::Community.where(platform_id: ::Current.platform.id)
                                             .or(BetterTogether::Community.where(id: ::Current.platform.community_id))
      communities.includes(:string_translations).i18n.order(:name)
    end

    # Set by the developer settings routes; a query string cannot set it.
    def personal_route?
      request.path_parameters[:personal].present?
    end

    # Auto-assign the current user's person as the application owner on create
    def resource_instance(attrs = {})
      @resource ||= resource_class.new(attrs)
      @resource.owner ||= current_user.person if current_user&.person
      instance_variable_set("@#{resource_name}", @resource)
    end
  end
end
