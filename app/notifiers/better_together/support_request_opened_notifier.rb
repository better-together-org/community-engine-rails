# frozen_string_literal: true

module BetterTogether
  # Tells support staff that someone asked for help.
  class SupportRequestOpenedNotifier < SupportNotifier
    required_param :support_request

    def title_key
      'request_opened'
    end
  end
end
