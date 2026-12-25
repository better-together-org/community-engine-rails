# frozen_string_literal: true

module BetterTogether
  # An event may name the page that tells its story, such as a report. The page must be on the event's platform.
  module EventMainPage
    extend ActiveSupport::Concern

    included do
      belongs_to :main_page, class_name: 'BetterTogether::Page', optional: true

      validate :main_page_on_same_platform, if: :main_page_id_changed?
    end

    private

    def main_page_on_same_platform
      return if main_page.blank? || main_page.platform_id == platform_id

      errors.add(:main_page_id, :other_platform)
    end
  end
end
