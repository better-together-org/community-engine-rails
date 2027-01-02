# frozen_string_literal: true

module BetterTogether
  # A member's own requests for help.
  class SupportRequestsController < ApplicationController
    include PerUserThrottling

    throttle_per_user :support_request_create, only: :create

    before_action :authenticate_user!
    before_action :disallow_robots
    before_action :set_support_request, only: %i[show close reopen]
    after_action :verify_authorized

    def index
      authorize BetterTogether::SupportRequest
      @support_requests = BetterTogether::SupportRequest
                          .where(platform_id: Current.platform.id, requester_id: helpers.current_person.id)
                          .order(updated_at: :desc).page(params[:page])
    end

    def show
      authorize @support_request
      # Staff have their own view, with notes and controls; notification links land here.
      return redirect_to support_queue_item_path(@support_request) if policy(@support_request).private_record?

      @messages = policy_scope(BetterTogether::SupportMessage)
                  .where(support_request_id: @support_request.id)
                  .includes(author: :string_translations).with_attached_files.order(:created_at)
    end

    def new
      @support_request = build_request
      authorize @support_request
      @recipient_platform = recipient_platform
    end

    def create
      @support_request = build_request(request_params)
      authorize @support_request
      creator = BetterTogether::Support::RequestCreator.new(request: @support_request, **message_params)
      return render_new_with_errors unless creator.call

      redirect_to support_request_path(@support_request), notice: t('better_together.support.notices.created')
    end

    def close
      change_status('closed', :close?)
    end

    def reopen
      change_status('open', :reopen?)
    end

    private

    def render_new_with_errors
      @recipient_platform = recipient_platform
      render :new, status: :unprocessable_entity
    end

    # Shown on the form so the person knows who will read what they write.
    def recipient_platform
      BetterTogether::Support::RecipientResolver.recipient_for(Current.platform, helpers.current_person)
    end

    def change_status(status, permission)
      authorize @support_request, permission
      BetterTogether::Support::StatusChange.call(request: @support_request, status:, actor: helpers.current_person)
      redirect_to support_request_path(@support_request), notice: t("better_together.support.notices.#{status}")
    end

    # A request the person may not see is reported as missing, not as forbidden.
    def set_support_request
      @support_request = policy_scope(BetterTogether::SupportRequest).find(params[:id])
    end

    def build_request(attributes = {})
      BetterTogether::SupportRequest.new(attributes.merge(platform: Current.platform,
                                                          requester: helpers.current_person))
    end

    def request_params
      params.require(:support_request).permit(:subject, :category)
    end

    def message_params
      permitted = params.require(:support_request).permit(:body, files: [])
      { body: permitted[:body], files: Array(permitted[:files]).grep(ActionDispatch::Http::UploadedFile) }
    end
  end
end
