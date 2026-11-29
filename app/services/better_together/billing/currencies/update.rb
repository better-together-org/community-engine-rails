# frozen_string_literal: true

module BetterTogether
  module Billing
    module Currencies
      # Saves the currencies a platform sells and gives credit in, and which one is the default.
      # Refused when the default is not among them, a code is unknown, or a currency being dropped is still in use.
      class Update
        LIVE_STATUSES = %w[active trialing past_due].freeze

        Result = Struct.new(:errors) do
          def success? = errors.empty?
        end

        def self.call(...) = new(...).call

        def initialize(platform:, enabled:, primary:)
          @platform = platform
          @enabled = Array(enabled).map { |code| code.to_s.strip.upcase }.compact_blank.uniq.sort
          @primary = primary.to_s.strip.upcase
        end

        def call
          errors = problems
          platform.update!(billing_currency_settings: { 'enabled' => enabled, 'primary' => primary }) if errors.empty?
          Result.new(errors)
        end

        # What still uses `code` on this platform, as short phrases keyed for the locale file.
        def self.uses_of(platform, code)
          { prices: platform.billing_prices.active.exists?(currency: code),
            subscriptions: live_subscriptions(platform, code).exists?,
            orders: platform.billing_orders.unpaid.exists?(currency: code),
            credit: platform.billing_credit_accounts.where(currency: code).exists?(['balance_cents > 0']) }
            .select { |_, used| used }.keys
        end

        # Every currency something on the platform still uses, whether or not the fallback list would have named it: a live
        # subscription can sit on an archived price, and credit or an open order outlives the price it came from.
        def self.currencies_in_play(platform)
          held = platform.billing_credit_accounts.where(CreditAccount.arel_table[:balance_cents].gt(0))
          [Configuration.enabled_currencies(platform), *[live_terms(platform), platform.billing_orders.unpaid, held]
            .map { |records| records.distinct.pluck(:currency) }].flatten.uniq
        end

        def self.live_terms(platform)
          platform.billing_subscription_terms.joins(:pay_subscription).where(pay_subscriptions: { status: LIVE_STATUSES })
        end

        def self.live_subscriptions(platform, code)
          live_terms(platform).where(currency: code)
        end

        private

        attr_reader :platform, :enabled, :primary

        def problems
          list = []
          list << [:none_enabled] if enabled.empty?
          list << [:unknown, (enabled - Pricing::SUPPORTED_CURRENCY_CODES).to_sentence] if (enabled - Pricing::SUPPORTED_CURRENCY_CODES).any?
          list << [:primary_not_enabled] unless enabled.include?(primary)
          list.concat(in_use)
        end

        def in_use
          (self.class.currencies_in_play(platform) - enabled).flat_map do |code|
            self.class.uses_of(platform, code).map { |use| [:"in_use_#{use}", code] }
          end
        end
      end
    end
  end
end
