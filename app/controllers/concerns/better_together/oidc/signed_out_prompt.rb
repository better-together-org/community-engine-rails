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
        return unless signed_out_with?(prompts)

        # `none` forbids any page, and may not be combined with another value.
        return answer_silently(prompts == ['none'] ? 'login_required' : 'invalid_request') if prompts.include?('none')

        redirect_to BetterTogether::Oidc.after_fresh_sign_in(request.fullpath) if asks_for_sign_in?(prompts)
      end

      def signed_out_with?(prompts)
        (prompts.any? || params.key?(:max_age)) && !warden.authenticate(scope: :user)
      end

      def asks_for_sign_in?(prompts)
        prompts.intersect?(BetterTogether::Oidc::SIGN_IN_PROMPTS) || params.key?(:max_age)
      end

      # Answers only for a sign-in app of this platform, at an address it registered. Others get the sign-in page.
      def answer_silently(error)
        target = params[:redirect_uri].to_s
        return unless registered_redirect?(target)

        url = URI.parse(target)
        answer = { error:, state: params[:state] }.compact.to_query
        url.query = [url.query, answer].compact.join('&')
        redirect_to url.to_s, allow_other_host: true
      end

      def registered_redirect?(target)
        client = BetterTogether::OauthApplication.find_by(uid: params[:client_id].to_s)
        sign_in_app_here?(client) &&
          ::Doorkeeper::OAuth::Helpers::URIChecker.valid_for_authorization?(target, client.redirect_uri)
      end

      def sign_in_app_here?(client)
        return false unless ::Current.platform&.identity_provider_enabled? && client&.usable_on?(::Current.platform)

        client.scopes.to_a.intersect?(BetterTogether::OauthApplication::IDENTITY_SCOPES)
      end
    end
  end
end
