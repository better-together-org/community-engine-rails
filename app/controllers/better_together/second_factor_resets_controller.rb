# frozen_string_literal: true

module BetterTogether
  # A platform's managers help a member who has lost their second factor.
  class SecondFactorResetsController < ApplicationController
    before_action :set_platform
    after_action :verify_authorized
    rate_limit to: 10, within: 10.minutes, by: -> { current_user&.id }, only: :create,
               with: -> { head :too_many_requests }

    # GET /host/platforms/:platform_id/second_factor_resets
    def index
      @reset = new_reset
      authorize @reset
      load_resets
    end

    # POST /host/platforms/:platform_id/second_factor_resets
    def create
      @email = params[:email].to_s.strip
      @reset = requested_reset
      authorize @reset
      return redirect_to_index(t('.requested')) if @reset.subject && @reset.save

      @reset.errors.add(:base, :not_eligible) unless @reset.subject
      load_resets
      render :index, status: :unprocessable_content
    end

    # DELETE /host/platforms/:platform_id/second_factor_resets/:id
    def destroy
      reset = MfaResetRequest.for_platform(@platform).find(params[:id])
      authorize reset, :cancel?
      reset.cancel!(by: current_user.person)
      redirect_to_index(t('.cancelled'))
    end

    private

    def set_platform
      @platform = ::BetterTogether::Platform.friendly.find(params[:platform_id])
    rescue ActiveRecord::RecordNotFound
      render_not_found
    end

    def requested_reset
      new_reset(subject: person_for(@email), requested_by: current_user.person, identity_check: params[:identity_check])
    end

    def new_reset(**attributes)
      MfaResetRequest.new(platform: @platform, **attributes)
    end

    def person_for(email)
      BetterTogether::User.for_platform(@platform).find_by(email: email.downcase)&.person
    end

    def load_resets
      @resets = MfaResetRequest.for_platform(@platform).includes(:subject, :requested_by).latest_first.limit(25)
    end

    def redirect_to_index(notice)
      redirect_to platform_second_factor_resets_path(@platform), status: :see_other, notice:
    end
  end
end
