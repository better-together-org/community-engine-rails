# frozen_string_literal: true

module BetterTogether
  module Billing
    # What a steward still has to do before the platform can sell: billing configured, a payment
    # method switched on, and in-force purchase agreements for each kind of purchase.
    #
    # A warning is a check that advises and never blocks: it shows in the list but does not stop the platform
    # being ready.
    #
    # It is a checklist for people. Checkout does not rely on it: each purchase runs its own
    # AgreementGate, which fails closed on the same facts.
    class Readiness
      Check = Data.define(:key, :ok, :purpose, :detail, :warning) do
        def initialize(**attributes) = super(warning: false, **attributes)
      end

      PURPOSES = %w[subscription one_time].freeze

      # A paid order is followed up by jobs on the billing queue (starting the subscription, renewals, reminders).
      # A queued job older than this means nothing is taking them.
      BACKLOG_AFTER = 5.minutes
      REDIS_ERRORS = [RedisClient::Error, Errno::ECONNREFUSED, Errno::EHOSTUNREACH, SocketError, Timeout::Error].freeze

      def self.call(platform) = new(platform).call

      def initialize(platform)
        @platform = platform
      end

      def call = Result.new(checks:)

      Result = Data.define(:checks) do
        def ready? = checks.reject(&:warning).all?(&:ok)
        def pending = checks.reject { |check| check.ok || check.warning }
        def warnings = checks.select { |check| check.warning && !check.ok }
      end

      private

      attr_reader :platform

      def checks
        [configured, method_enabled, processor_installed, worker, *PURPOSES.map { |purpose| agreements_for(purpose) },
         tax_registration]
      end

      def configured = Check.new(key: :configured, ok: Billing.configurable?(platform), purpose: nil, detail: nil)

      def method_enabled
        Check.new(key: :method_enabled, ok: Configuration.processors_for(platform).any?, purpose: nil, detail: nil)
      end

      # An enabled method, or a plan or product that is on sale, can name a processor no adapter is registered for
      # (its extension gem was removed or never installed). Buyers would meet it only at checkout, so say it here.
      def processor_installed
        missing = missing_processors
        Check.new(key: :processor_installed, ok: missing.empty?, purpose: nil, detail: missing.empty? ? [] : [:processor_not_installed])
      end

      def missing_processors
        installed = Billing.processor_names.map(&:to_s)
        named = ProcessorSetting.enabled.where(platform:).pluck(:processor) +
                Product.where(platform:, active: true, listed: true).where.not(processor: nil).pluck(:processor)
        named.map(&:to_s).uniq - installed
      end

      # Whether a background worker is taking jobs from the billing queue. Without one, a paid order never turns
      # into a subscription. Only a Sidekiq deployment can be checked; any other queue adapter counts as fine.
      def worker
        problem = worker_problem
        Check.new(key: :worker, ok: problem.nil?, purpose: nil, detail: Array(problem))
      end

      def worker_problem
        return unless ActiveJob::Base.queue_adapter_name.to_s == 'sidekiq'

        queue = ApplicationJob.new.queue_name.to_s
        return :no_worker unless Sidekiq::ProcessSet.new(false).any? { |process| Array(process['queues']).include?(queue) }

        :backlog if Sidekiq::Queue.new(queue).latency > BACKLOG_AFTER
      rescue *REDIS_ERRORS
        :unreachable
      end

      # Tax rates are set up but no registration says who collects them, so orders show no tax at all.
      # A warning only: a platform may be exempt or not selling taxed goods yet.
      def tax_registration
        gap = platform.billing_tax_rates.kept.exists? && !platform.billing_tax_registrations.exists?
        Check.new(key: :tax_registration, ok: !gap, purpose: nil, detail: gap ? [:no_tax_registration] : [], warning: true)
      end

      def agreements_for(purpose)
        gate = Checkout::AgreementGate.new(platform:, purpose:, signer: nil)
        Check.new(key: :agreements, ok: gate.ready?, purpose:, detail: gate.problems.map(&:code).uniq)
      end
    end
  end
end
