# frozen_string_literal: true

module BetterTogether
  # Host-dashboard view of one platform's signing keys: status and rotation only.
  # No action reads or writes key material on behalf of a person.
  class OidcSigningKeysController < ApplicationController
    before_action :set_platform
    after_action :verify_authorized

    # GET /host/platforms/:platform_id/signing_keys
    def index
      authorize new_key
      @signing_keys = OidcSigningKey.for_platform(@platform).order(activated_at: :desc)
    end

    # POST /host/platforms/:platform_id/signing_keys/rotate
    def rotate
      authorize new_key

      # A leaked key must be withdrawable even while the provider is off.
      outcome = if @platform.identity_provider_available?
                  rotate_key(revoke: params[:revoke].present?)
                elsif params[:revoke].present?
                  OidcSigningKey.revoke_all!(@platform)
                  { notice: t('.withdrawn') }
                else
                  { alert: t('.unavailable') }
                end
      redirect_to platform_oidc_signing_keys_path(@platform), status: :see_other, **outcome
    end

    private

    def rotate_key(revoke:)
      OidcSigningKey.rotate!(@platform, revoke:)
      { notice: t(revoke ? '.revoked' : '.rotated') }
    end

    def set_platform
      @platform = ::BetterTogether::Platform.friendly.find(params[:platform_id])
    rescue ActiveRecord::RecordNotFound
      render_not_found
    end

    # Built away from the association so that it never appears in a listing.
    def new_key
      OidcSigningKey.new(platform: @platform)
    end
  end
end
