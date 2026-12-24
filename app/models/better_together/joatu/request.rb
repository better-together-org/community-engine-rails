# frozen_string_literal: true

module BetterTogether
  module Joatu
    # Request represents a need someone wants fulfilled
    class Request < PlatformRecord
      include Creatable
      include Exchange
      include Metrics::Viewable
      include Reportable
      include Monitorable
      include Holdable

      monitors :name, :description, :requestor_name
      monitoring_exempt requestor_email: 'an address to reply to, not something others read'
      include ResponseLinkable
      include Searchable

      has_many :offers, class_name: 'BetterTogether::Joatu::Offer', through: :agreements

      categorizable class_name: '::BetterTogether::Joatu::Category'

      searchable pg_search: {
        against: %i[status urgency],
        using: {
          tsearch: {
            prefix: true,
            dictionary: 'simple'
          }
        }
      }

      # Response link associations and nested attributes
      response_linkable

      def self.permitted_attributes(id: true, destroy: false)
        super + response_link_permitted_attributes
      end

      def after_agreement_acceptance!(offer:) # rubocop:disable Lint/UnusedMethodArgument
        nil
      end
    end
  end
end
