# frozen_string_literal: true

module BetterTogether
  # The help landing page: where anyone starts when they need help.
  class SupportController < ApplicationController
    skip_before_action :check_platform_privacy

    def show
      @open_count = current_person ? my_open_requests.count : 0
    end

    private

    def current_person
      helpers.current_person
    end

    def my_open_requests
      BetterTogether::SupportRequest.where(platform_id: Current.platform&.id, requester_id: current_person.id)
                                    .where.not(status: %w[resolved closed])
    end
  end
end
