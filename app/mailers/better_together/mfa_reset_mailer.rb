# frozen_string_literal: true

module BetterTogether
  # Tells a person that a reset of their second factor was asked for, stopped or carried out.
  class MfaResetMailer < ApplicationMailer
    before_action :load_request

    def requested
      @cancel_url = BetterTogether::Engine.routes.url_helpers.second_factor_reset_cancellation_url(
        **default_url_options, token: @request.cancel_token
      )
      notify
    end

    def cancelled
      notify
    end

    def completed
      notify
    end

    private

    def load_request
      @request = params[:request]
      @platform = @request.platform
      @person = @request.subject
      self.locale = @person.locale
      self.time_zone = @person.time_zone
    end

    def notify
      mail(to: @person.user.email, subject: default_i18n_subject(platform: @platform.name))
    end
  end
end
