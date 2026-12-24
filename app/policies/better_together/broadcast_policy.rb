# frozen_string_literal: true

module BetterTogether
  # Senders manage their platform's or community's broadcasts. Recipients read what was sent to them.
  # Platform managers read sent broadcasts as they read community content: public communities only.
  class BroadcastPolicy < PlatformRecordPolicy
    prepend BetterTogether::HeldContentPolicy

    def index?
      user.present?
    end

    def show?
      return false unless user.present? && record_on_current_platform?

      sender? || (record.sent? && (recipient? || platform_reader?))
    end

    def create?
      user.present? && record_on_current_platform? && sender?
    end

    def new?
      create?
    end

    def update?
      create? && record.draft?
    end

    def edit?
      update?
    end

    def preview?
      create?
    end

    def test_send?
      create? && record.open?
    end

    def deliver?
      create? && record.open?
    end

    def cancel?
      create? && (record.scheduled? || record.sending?)
    end

    # What the person sends, was sent, or may read as a platform manager.
    class Scope < PlatformRecordPolicy::Scope
      prepend BetterTogether::HeldContentScope

      def resolve
        return scope.none unless user.present? && agent

        relations = [sent_by_me, received, read_as_platform_manager].compact
        relations.inject(:or)
      end

      private

      def table
        BetterTogether::Broadcast.arel_table
      end

      def base
        platform_scoped
      end

      def sent_by_me
        sent = base.where(community_id: sending_community_ids)
        return sent unless permitted_to?('send_platform_broadcasts', current_platform)

        sent.or(base.where(community_id: nil))
      end

      def sending_community_ids
        BetterTogether::Community.where(platform_id: current_platform&.id,
                                        id: agent.person_community_memberships.current.select(:joinable_id))
                                 .select { |community| permitted_to?('send_community_broadcasts', community) }
                                 .map(&:id)
      end

      def received
        events = Noticed::Event.where(record_type: BetterTogether::Broadcast.name,
                                      id: agent.notifications.select(:event_id))
        base.where(status: 'sent', id: events.select(:record_id))
      end

      # A community is only public in effect while its platform is.
      def public_community_ids
        return [] unless current_platform&.privacy == 'public'

        BetterTogether::Community.where(platform_id: current_platform.id, privacy: 'public').select(:id)
      end

      def read_as_platform_manager
        return unless platform_manager?

        base.where(status: 'sent', community_id: public_community_ids)
            .or(base.where(status: 'sent', community_id: nil))
      end
    end

    private

    def sender?
      BroadcastSender.permitted?(agent, record)
    end

    def recipient?
      agent.notifications.joins(:event)
           .exists?(noticed_events: { record_type: record.class.name, record_id: record.id })
    end

    def platform_reader?
      platform_manager? && (record.community.nil? || privacy_public?(record.community))
    end
  end
end
