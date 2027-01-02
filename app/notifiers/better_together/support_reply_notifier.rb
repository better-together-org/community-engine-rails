# frozen_string_literal: true

module BetterTogether
  # Tells the other side of a thread that there is a new reply.
  class SupportReplyNotifier < SupportNotifier
    required_param :support_request

    def title_key
      params[:staff_side] ? 'requester_replied' : 'staff_replied'
    end
  end
end
