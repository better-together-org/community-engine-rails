# frozen_string_literal: true

module BetterTogether
  # One request, for the holder of its emailed link. The link only shows a page; every change
  # is a button press, so a mail scanner that opens links confirms nothing.
  class SupportGuestRequestsController < ApplicationController
    include SupportFileDelivery

    # The emailed link is the key, on private platforms too. It is never kept for a later sign-in.
    skip_before_action :check_platform_privacy
    skip_before_action :store_user_location!
    before_action :disallow_robots
    before_action :keep_link_private
    before_action :set_support_request
    after_action :verify_authorized, unless: -> { @support_request.nil? }

    def show
      authorize @support_request, :guest_show?
      load_messages
    end

    def confirm
      authorize @support_request, :guest_show?
      BetterTogether::Support::GuestConfirmation.call(@support_request) if policy(@support_request).guest_confirm?
      back_to_request('confirmed')
    end

    def reply
      authorize @support_request, :guest_reply?
      message = @support_request.messages.new(body: params.dig(:support_message, :body), source: 'public')
      return back_to_request('replied') if BetterTogether::Support::ReplyCreator.new(message:).call

      render_rejected(message)
    end

    def close
      authorize @support_request, :guest_reply?
      BetterTogether::Support::StatusChange.call(request: @support_request, status: 'closed', actor: nil)
      back_to_request('closed')
    end

    def file
      authorize @support_request, :guest_show?
      message = @support_request.messages.kind_reply.find(params[:message_id])
      send_support_file(message, params[:file_id])
    end

    private

    def keep_link_private
      @private_link_page = true
      # Sends the site's address only, never the link; forms still pass the origin check.
      response.headers['Referrer-Policy'] = 'strict-origin'
      response.headers['Cache-Control'] = 'no-store'
    end

    def set_support_request
      @token = params[:token].to_s
      @support_request = BetterTogether::SupportRequest.find_by_token_for(:guest_access, @token)
      return if @support_request && @support_request.platform_id == Current.platform&.id

      @support_request = nil
      render :expired, status: :not_found
    end

    def load_messages
      @messages = @support_request.messages.where.not(kind: 'internal_note').includes(:author).with_attached_files.order(:created_at)
    end

    def render_rejected(message)
      @reply_body = message.body
      load_messages
      flash.now[:alert] = message.errors.full_messages.uniq.to_sentence
      render :show, status: :unprocessable_entity
    end

    def back_to_request(notice)
      redirect_to support_guest_request_path(token: @token), notice: t("better_together.support.notices.#{notice}")
    end
  end
end
