# frozen_string_literal: true

module BetterTogether
  module Support
    # Who hears about a request, and on which platform. Notices never carry what was written.
    class Notifications
      FALLBACK_ROLES = %w[platform_steward].freeze

      def initialize(request)
        @request = request
      end

      def request_opened
        notify_staff(BetterTogether::SupportRequestOpenedNotifier)
      end

      def replied(message)
        return notify_requester if message.author_id != request.requester_id

        notify_staff(BetterTogether::SupportReplyNotifier)
      end

      # Holders of manage_platform_support on the recipient platform; the assignee alone while
      # they are still one of them.
      def staff
        holders = members(permission: 'manage_platform_support')
        return [request.assignee] if holders.include?(request.assignee)

        holders.presence || members(roles: FALLBACK_ROLES)
      end

      private

      attr_reader :request

      def platform
        request.recipient_platform
      end

      def members(roles: nil, permission: nil)
        memberships = BetterTogether::PersonPlatformMembership.active.where(joinable: platform).includes(:member)
        memberships = memberships.joins(:role).where(better_together_roles: { identifier: roles }) if roles
        memberships = with_permission(memberships, permission) if permission
        memberships.map(&:member).uniq - [request.requester]
      end

      def with_permission(memberships, identifier)
        memberships.joins(role: :resource_permissions)
                   .where(better_together_resource_permissions: { identifier: })
      end

      def notify_staff(notifier)
        deliver(notifier, staff, platform, staff_side: true)
      end

      def notify_requester
        deliver(BetterTogether::SupportReplyNotifier, [request.requester].compact, request.platform, staff_side: false)
      end

      # Stored and linked on the platform where the recipient will read it.
      def deliver(notifier, people, on_platform, staff_side:)
        return if people.empty?

        Current.set(platform: on_platform) do
          notifier.with(record: request, support_request: request, staff_side:).deliver_later(people)
        end
      end
    end
  end
end
