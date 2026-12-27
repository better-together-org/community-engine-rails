# frozen_string_literal: true

module BetterTogether
  module Joatu
    # Concern for shared Offer/Request behavior
    module Exchange
      extend ActiveSupport::Concern

      STATUS_VALUES = {
        open: 'open',
        matched: 'matched',
        fulfilled: 'fulfilled',
        closed: 'closed'
      }.freeze
      URGENCY_VALUES = {
        low: 'low',
        normal: 'normal',
        high: 'high',
        critical: 'critical'
      }.freeze

      included do # rubocop:todo Metrics/BlockLength
        include BetterTogether::Categorizable
        include BetterTogether::Translatable
        include BetterTogether::FriendlySlug
        include BetterTogether::Privacy
        include BetterTogether::Authorable

        enum :status, STATUS_VALUES, prefix: :status
        enum :urgency, URGENCY_VALUES, prefix: :urgency

        belongs_to :address,
                   class_name: 'BetterTogether::Address',
                   optional: true,
                   autosave: true
        belongs_to :target, polymorphic: true, optional: true
        has_many :agreements,
                 class_name: 'BetterTogether::Joatu::Agreement',
                 dependent: :destroy

        translates :name, type: :string
        translates :description, backend: :action_text

        slugged :name, dependent: :delete_all

        validates :name, :description, :creator, presence: true
        validates :categories, presence: true
        validates :status, presence: true, inclusion: { in: STATUS_VALUES.values }
        validates :urgency, presence: true, inclusion: { in: URGENCY_VALUES.values }
        validates :target_type, presence: true, if: :target_id?

        accepts_nested_attributes_for :address, allow_destroy: true

        after_commit :notify_matches, on: :create
        after_create :add_creator_as_exchange_contributor
      end

      class_methods do
        def permitted_attributes(id: false, destroy: false, exclude_extra: false)
          super +
            %i[target_type target_id address_id status urgency privacy] +
            [{ address_attributes: BetterTogether::Address.permitted_attributes(id: true, destroy: true) }]
        end
      end

      def self.included_in_models
        @included_in_models ||= begin
          Rails.application.eager_load! unless Rails.env.production?
          ActiveRecord::Base.descendants.select { |model| model.include?(self) }
        end
      end

      # Return matching counterpart records (requests for offers, offers for requests)
      def find_matches
        BetterTogether::Joatu::Matchmaker.match(self)
      end

      private

      def add_creator_as_exchange_contributor
        add_contributor(
          creator,
          role: BetterTogether::Authorship::EXCHANGE_INITIATOR_ROLE,
          contribution_type: BetterTogether::Authorship::COMMUNITY_EXCHANGE_CONTRIBUTION
        )
      end

      def notify_matches
        find_matches.find_each do |other|
          next if creator&.block_between?(other.creator)

          offer_rec, request_rec = is_a?(BetterTogether::Joatu::Offer) ? [self, other] : [other, self]
          recipients = match_recipients(offer_rec, request_rec)
          next if recipients.empty?

          BetterTogether::Joatu::MatchNotifier.with(offer: offer_rec, request: request_rec, record: offer_rec)
                                              .deliver_later(recipients)
        end
      end

      # A creator is told about a match only if they could open the other record.
      def match_recipients(offer_rec, request_rec)
        [[offer_rec.creator, request_rec], [request_rec.creator, offer_rec]].filter_map do |person, counterpart|
          person if person && BetterTogether::Joatu::Matchmaker.visible_to?(counterpart, person.user)
        end
      end
    end
  end
end
