# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Nothing is queued, and queued jobs return at once, while alerts are off or have no
    # source. Runs on the default queue, which every host already works.
    class BaseJob < ApplicationJob
      queue_as :default

      before_enqueue { throw :abort unless self.class.work_available? }

      around_perform do |job, block|
        block.call if job.class.work_available?
      end

      def self.work_available?
        HazardAlerts.enabled?
      end
    end
  end
end
