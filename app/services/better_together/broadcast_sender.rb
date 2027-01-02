# frozen_string_literal: true

module BetterTogether
  # The one way the web and the API send, schedule, cancel and test a broadcast.
  class BroadcastSender
    # Why a send, schedule or cancel did not happen; the message is shown to the sender.
    class Refused < StandardError
      attr_reader :reason

      def initialize(reason)
        @reason = reason
        super(I18n.t("better_together.broadcasts.refused.#{reason}"))
      end
    end

    def self.permitted?(person, broadcast)
      return false unless person

      if broadcast.community
        person.permitted_to?('send_community_broadcasts', broadcast.community)
      else
        person.permitted_to?('send_platform_broadcasts', broadcast.platform)
      end
    end

    def initialize(broadcast, by:)
      @broadcast = broadcast
      @by = by
    end

    def send_now
      hand_over(status: 'sending', scheduled_at: nil) { BroadcastDeliveryJob.perform_later(broadcast.id) }
    end

    def schedule(time)
      raise Refused, :schedule_time unless time && time > Time.current

      hand_over(status: 'scheduled', scheduled_at: time) do
        BroadcastDeliveryJob.set(wait_until: time).perform_later(broadcast.id)
      end
    end

    def cancel
      # 'sending' too, so a send whose job was lost can be stopped. A running delivery holds the row lock and
      # leaves it sent, so it cannot be canceled from under the job.
      updated = transition(%w[scheduled sending], status: 'canceled')
      raise Refused, :not_scheduled unless updated
    end

    # One copy to the person asking, without creating a notice or counting as sent.
    def test
      check_mailing_address
      BetterTogether::NoticeMailer.with(event: broadcast.notifier, recipient: by).notice.deliver_now
    end

    private

    attr_reader :broadcast, :by

    # Claims the broadcast and queues its job; if queuing fails the claim is undone, so it can be tried again.
    def hand_over(attributes)
      previous = broadcast.slice(:status, :scheduled_at, :sent_by_id).symbolize_keys
      claim(attributes)
      begin
        yield
      rescue StandardError
        transition([attributes[:status]], previous)
        raise
      end
    end

    def claim(attributes)
      check_mailing_address
      raise Refused, :already_sent unless transition(%w[draft scheduled], attributes.merge(sent_by_id: by.id))
    end

    # A single conditional UPDATE, so two clicks or two requests cannot both claim the broadcast.
    def transition(from, attributes)
      scope = BetterTogether::Broadcast.where(id: broadcast.id, status: from)
      changed = scope.update_all(attributes.merge(updated_at: Time.current)) == 1 # rubocop:disable Rails/SkipsModelValidations
      broadcast.reload if changed
      changed
    end

    def check_mailing_address
      raise Refused, :mailing_address unless broadcast.mailing_address
    end
  end
end
