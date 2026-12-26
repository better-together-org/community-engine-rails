# frozen_string_literal: true

module BetterTogether
  # Replies in a support thread, and the files sent with them.
  class SupportMessagesController < ApplicationController
    include PerUserThrottling

    throttle_per_user :support_message_create, only: :create

    before_action :authenticate_user!
    before_action :disallow_robots
    before_action :set_support_request
    after_action :verify_authorized

    def create
      message = build_message
      authorize message
      return render_rejected(message) unless BetterTogether::Support::ReplyCreator.new(message:).call

      redirect_to thread_path, notice: t('better_together.support.notices.replied')
    end

    # Files are served only through here, so the thread's access rules apply to them.
    def download
      file = readable_message.files.find(params[:file_id])
      return head :not_found unless released?(file.blob)

      send_data file.download, filename: file.filename.to_s, type: file.content_type, disposition: 'attachment'
    end

    private

    def staff_view?
      policy(@support_request).private_record?
    end

    def thread_path
      staff_view? ? support_queue_item_path(@support_request) : support_request_path(@support_request)
    end

    def thread_template
      @assignees = BetterTogether::Support::Notifications.new(@support_request).holders if staff_view?
      staff_view? ? 'better_together/support_queue/show' : 'better_together/support_requests/show'
    end

    # Shows the thread again with what was typed, so nothing is lost.
    def render_rejected(message)
      keep_typed(message)
      @messages = policy_scope(BetterTogether::SupportMessage)
                  .where(support_request_id: @support_request.id)
                  .includes(author: :string_translations).with_attached_files.order(:created_at)
      flash.now[:alert] = message.errors.full_messages.uniq.to_sentence
      render thread_template, status: :unprocessable_entity
    end

    # Kept apart: a rejected note must never land in the box that sends to the requester.
    def keep_typed(message)
      message.kind_internal_note? ? (@note_body = message.body) : (@reply_body = message.body)
    end

    def readable_message
      @support_request.messages.find(params[:id]).tap { |message| authorize message, :show? }
    end

    def set_support_request
      @support_request = policy_scope(BetterTogether::SupportRequest).find(params[:support_request_id])
    end

    def build_message
      permitted = params.require(:support_message).permit(:body, :kind, files: [])
      kind = permitted[:kind] == 'internal_note' ? 'internal_note' : 'reply'
      @support_request.messages.new(body: permitted[:body], kind:, author: helpers.current_person).tap do |message|
        files = Array(permitted[:files]).grep(ActionDispatch::Http::UploadedFile)
        message.files.attach(files) if files.any?
      end
    end

    def released?(blob)
      BetterTogether::ContentSecurity::BlobAccessPolicy.catch_all_releasable?(blob)
    end
  end
end
