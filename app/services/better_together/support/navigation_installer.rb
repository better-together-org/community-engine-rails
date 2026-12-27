# frozen_string_literal: true

module BetterTogether
  module Support
    # Adds the support links to a platform's navigation. It only adds what is missing, so it can
    # be run again and never undoes what a steward renamed, moved or hid.
    class NavigationInstaller
      FOOTER = { identifier: 'get-support', key: 'get_support', route_name: 'support_url', privacy: 'public' }.freeze
      HOST = {
        identifier: 'support-queue', key: 'support_queue', route_name: 'support_queue_url',
        visibility_strategy: 'permission', permission_identifier: 'manage_platform_support', privacy: 'private'
      }.freeze

      def self.call(platform)
        new(platform).call
      end

      def initialize(platform)
        @platform = platform
      end

      def call
        Current.set(platform:) do
          add(area('platform-footer'), FOOTER)
          add(area('platform-host'), HOST, parent_identifier: 'host-nav')
        end
      end

      private

      attr_reader :platform

      def area(identifier)
        BetterTogether::NavigationArea.find_by(identifier:, platform:)
      end

      def add(area, link, parent_identifier: nil)
        return unless area
        # Identifiers are unique across the platform, and a steward may have moved the link elsewhere.
        return if BetterTogether::NavigationItem.exists?(platform_id: platform.id, identifier: link[:identifier])

        parent = area.navigation_items.find_by(identifier: parent_identifier) if parent_identifier
        return if parent_identifier && !parent

        create_item(area, link, parent)
      end

      def create_item(area, link, parent)
        siblings = area.navigation_items.where(parent_id: parent&.id)
        item = area.navigation_items.new(
          link.except(:key).merge(parent:, item_type: 'link', visible: true, protected: true,
                                  position: siblings.maximum(:position).to_i + 1)
        )
        name_in_every_language(item, link[:key])
        item.save!
      end

      def name_in_every_language(item, key)
        I18n.available_locales.each do |locale|
          Mobility.with_locale(locale) { item.title = I18n.t("better_together.support.nav.#{key}", locale:) }
        end
      end
    end
  end
end
