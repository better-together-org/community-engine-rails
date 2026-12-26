# frozen_string_literal: true

module BetterTogether
  module Content
    # Who is on a governing body: listed holders only, now or on a past date, with past terms if asked.
    class GovernanceRosterBlock < Block
      include ::BetterTogether::Content::GoverningBodyBlock

      DISPLAY_STYLES = %w[grid list].freeze

      store_attributes :content_data do
        display_style String, default: 'grid'
        show_past     String, default: 'false'
        as_of         String, default: ''
      end

      validates :display_style, inclusion: { in: DISPLAY_STYLES }
      validate :as_of_is_a_date

      def self.extra_permitted_attributes
        super + %i[body_id display_style show_past as_of]
      end

      def show_past?
        show_past == 'true' && as_of_date.nil?
      end

      def as_of_date
        Date.iso8601(as_of) if as_of.present?
      rescue Date::Error
        nil
      end

      private

      def as_of_is_a_date
        errors.add(:as_of, :invalid) if as_of.present? && as_of_date.nil?
      end
    end
  end
end
