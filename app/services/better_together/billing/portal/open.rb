# frozen_string_literal: true

module BetterTogether
  module Billing
    module Portal
      # Opens the processor's own page where a person updates their card and reads their invoices, for a payment method
      # held at a vendor (not cash, a cheque or store credit, which Community Engine settles itself). The processor and
      # the customer come from what the person already paid through on this platform, never from the request, so one
      # person can never be sent to another's portal. Returns an https URL.
      class Open
        class Unavailable < StandardError; end

        def self.call(...) = new(...).call

        # Whether this person has a payment method at a processor that offers a portal, so the button is worth showing.
        def self.available?(platform:, person:) = new(platform:, person:, return_url: nil).candidate.present?

        def initialize(platform:, person:, return_url:)
          @platform = platform
          @person = person
          @return_url = return_url
        end

        def call
          customer = candidate or raise Unavailable, 'there is no processor payment method to manage'

          session = adapter_for(customer).create_portal_session(context: context_for(customer), owner: person, return_url:)
          https(session.respond_to?(:url) ? session.url : session)
        rescue ProcessorAdapter::UnsupportedCapabilityError, ProcessorAdapter::ContractError
          raise Unavailable, 'the processor has no portal'
        end

        # The person's own customer at a vendor processor on this platform whose adapter offers a portal; newest default first.
        def candidate
          person.pay_customers.for_platform(platform).active.order(default: :desc, created_at: :desc).detect { |customer| portal?(customer) }
        end

        private

        attr_reader :platform, :person, :return_url

        def portal?(customer)
          !Billing.local_method?(customer.processor) && adapter_for(customer)&.supports?(:portal) && context_for(customer).present?
        rescue ProcessorAdapter::ContractError
          false
        end

        def adapter_for(customer) = Billing.processor_adapter(customer.processor)

        def context_for(customer) = Configuration.context_for(platform, customer.processor)

        def https(url)
          uri = URI.parse(url.to_s)
          raise Unavailable, 'the processor gave no usable address' unless uri.is_a?(URI::HTTPS) && uri.host.present?

          uri.to_s
        rescue URI::InvalidURIError
          raise Unavailable, 'the processor gave no usable address'
        end
      end
    end
  end
end
