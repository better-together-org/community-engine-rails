# frozen_string_literal: true

module BetterTogether
  # Web UI controller for managing OAuth applications.
  # Platform managers can manage all applications; owners can manage their own.
  # Available under the host dashboard.
  class OauthApplicationsController < ResourceController
    SIGN_IN_ATTRIBUTES = %i[community_id post_logout_redirect_uris].freeze
    helper_method :platform_manager?, :sign_in_communities

    protected

    def resource_class
      ::BetterTogether::OauthApplication
    end

    def resource_collection
      policy_scope(resource_class).order(created_at: :desc)
    end

    # Only platform managers decide who may sign in through an app and where it may send them afterwards.
    def resource_params
      permitted = super
      platform_manager? ? permitted : permitted.except(*SIGN_IN_ATTRIBUTES)
    end

    def platform_manager?
      current_user&.person&.platform_manager?(::Current.platform)
    end

    def sign_in_communities
      communities = BetterTogether::Community.where(platform_id: ::Current.platform.id)
                                             .or(BetterTogether::Community.where(id: ::Current.platform.community_id))
      communities.i18n.order(:name)
    end

    # Auto-assign the current user's person as the application owner on create
    def resource_instance(attrs = {})
      @resource ||= resource_class.new(attrs)
      @resource.owner ||= current_user.person if current_user&.person
      instance_variable_set("@#{resource_name}", @resource)
    end
  end
end
