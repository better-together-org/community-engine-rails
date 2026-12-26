# frozen_string_literal: true

module BetterTogether
  module Oidc
    # For the authorize page. Authentication throws before the OpenID Connect gem reads `prompt`,
    # so a signed-out person's prompt is answered first.
    module SignedOutPrompt
      extend ActiveSupport::Concern

      included do
        prepend_before_action :answer_signed_out_prompt, only: :new
      end

      private

      def answer_signed_out_prompt
        prompts = params[:prompt].to_s.split
        return if prompts.empty? || warden.authenticate(scope: :user)

        return answer_login_required if prompts == ['none']

        redirect_without_login_prompt(prompts) if prompts.include?('login')
      end

      # Signing in now is the fresh sign-in asked for; keeping `login` would ask a second time.
      def redirect_without_login_prompt(prompts)
        query = request.query_parameters.merge('prompt' => (prompts - ['login']).join(' ')).compact_blank
        redirect_to "#{request.path}?#{query.to_query}"
      end

      # Only ever answers a redirect URI the named client has registered.
      def answer_login_required
        target = params[:redirect_uri].to_s
        return unless registered_redirect?(target)

        url = URI.parse(target)
        answer = { error: 'login_required', state: params[:state] }.compact.to_query
        url.query = [url.query, answer].compact.join('&')
        redirect_to url.to_s, allow_other_host: true
      end

      def registered_redirect?(target)
        client = BetterTogether::OauthApplication.find_by(uid: params[:client_id].to_s)
        client.present? &&
          ::Doorkeeper::OAuth::Helpers::URIChecker.valid_for_authorization?(target, client.redirect_uri)
      end
    end
  end
end
