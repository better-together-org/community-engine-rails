# frozen_string_literal: true

module BetterTogether
  # Tells the person who asked that their request went to the operator, or that it is resolved.
  class SupportEscalationNotifier < SupportNotifier
    required_param :support_request
    required_param :key

    def title_key
      params[:key]
    end
  end
end
