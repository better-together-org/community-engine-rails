# frozen_string_literal: true

module BetterTogether
  # Web UI controller for managing OAuth applications.
  # Platform managers can manage all applications; owners can manage their own.
  # Available under the host dashboard.
  class OauthApplicationsController < ResourceController
    SIGN_IN_ATTRIBUTES = %i[community_id post_logout_redirect_uris].freeze
    NEW_SECRET = 'better_together_new_oauth_secret'
    helper_method :platform_manager?, :sign_in_communities
    after_action :keep_new_secret, only: :create

    def show
      kept = session.delete(NEW_SECRET)
      @new_secret = kept['secret'] if kept && kept['id'] == @resource.id
      super
    end

    protected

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

    # Auto-assign the current user's person as the application owner on create
    def resource_instance(attrs = {})
      @resource ||= resource_class.new(attrs)
      @resource.owner ||= current_user.person if current_user&.person
      instance_variable_set("@#{resource_name}", @resource)
    end
  end
end
