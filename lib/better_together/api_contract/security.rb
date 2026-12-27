# frozen_string_literal: true

module BetterTogether
  module ApiContract
    # The credentials one controller action accepts, read from the controller.
    module Security
      module_function

      def signed_in(controller_name, action)
        controller = "#{controller_name}_controller".camelize.constantize
        bearer = { 'bearer_auth' => [] }
        # A Devise session check on top of the API one turns OAuth tokens away.
        return [bearer] if controller._process_action_callbacks.any? { |callback| callback.filter == :authenticate_user! }

        [bearer, *oauth(controller.required_scopes_for_action(action).map(&:to_s).sort)]
      end

      # Any one of several scopes is enough, so each is its own requirement.
      def oauth(scopes)
        return [{ 'oauth2' => [] }] if scopes.empty?

        scopes.map { |scope| { 'oauth2' => [scope] } }
      end
    end
  end
end
