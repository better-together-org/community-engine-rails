# frozen_string_literal: true

module BetterTogether
  # Switches off one notice kind from a signed email link. GET only asks for confirmation; POST does it,
  # both from the confirm button and from a mail client's one-click List-Unsubscribe request.
  # The signed token is the authorization: it names one person, one kind and one platform.
  class NoticeUnsubscribesController < ApplicationController
    skip_before_action :check_platform_privacy
    # One-click requests from mail clients carry no CSRF token or session.
    skip_forgery_protection only: :create
    skip_third_party_tracking

    before_action :set_claim, except: :preferences

    # The settings route does not exist for signed-out visitors, so sign them in first and bring them back.
    def preferences
      return redirect_to settings_path(locale: I18n.locale) if user_signed_in?

      store_location_for(:user, settings_path(locale: I18n.locale))
      redirect_to new_user_session_path(locale: I18n.locale)
    end

    def show; end

    def create
      @claim.person.switch_off_notice!(@claim.kind)
    end

    private

    def set_claim
      response.set_header('Referrer-Policy', 'no-referrer')
      response.set_header('X-Robots-Tag', 'noindex, nofollow')
      @claim = BetterTogether::NoticeUnsubscribeToken.read(params[:token], platform: Current.platform)
      render :invalid, status: :not_found unless @claim
    end
  end
end
