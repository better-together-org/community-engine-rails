# frozen_string_literal: true

module BetterTogether
  # Asking for help without signing in.
  class SupportPublicRequestsController < ApplicationController
    include BotProtectedSubmissions

    # Host apps may set this, or override +validate_captcha_if_enabled?+, to add a captcha.
    class_attribute :captcha_validation_proc, default: nil

    # People locked out of a private platform must still be able to ask for help.
    skip_before_action :check_platform_privacy
    before_action :send_members_to_their_form, only: %i[new create]
    before_action :disallow_robots
    after_action :verify_authorized, except: :sent

    def new
      @support_request = build_request(category: params[:category].presence_in(SupportRequest::CATEGORIES.keys))
      authorize @support_request, :create?
    end

    def create
      @support_request = build_request(request_params)
      authorize @support_request, :create?
      return render_again unless human? && intake.valid?

      return render_busy if intake.call == :busy

      redirect_to support_contact_sent_path
    end

    def sent; end

    private

    def send_members_to_their_form
      redirect_to new_support_request_path if current_user
    end

    def human?
      return false unless bot_protected_submission_valid?(form_id: :support_request, resource: @support_request)
      return true if validate_captcha_if_enabled?

      @support_request.errors.add(:base, t('better_together.bot_defense.errors.generic'))
      false
    end

    def validate_captcha_if_enabled?
      captcha_validation_proc ? instance_exec(&captcha_validation_proc) : true
    end

    def intake
      @intake ||= BetterTogether::Support::PublicIntake.new(request: @support_request,
                                                            body: params.dig(:support_request, :body))
    end

    def render_again
      render :new, status: :unprocessable_entity
    end

    def render_busy
      @support_request.errors.add(:base, t('better_together.support.notices.busy'))
      render :new, status: :too_many_requests
    end

    def build_request(attributes)
      BetterTogether::SupportRequest.new(attributes.to_h.merge(platform: Current.platform, source: 'public',
                                                               status: 'unconfirmed', guest_locale: I18n.locale))
    end

    def request_params
      params.require(:support_request).permit(:subject, :category, :guest_name, :guest_email)
    end
  end
end
