# frozen_string_literal: true

module BetterTogether
  # Compose, preview and send platform broadcasts and community announcements.
  class BroadcastsController < ApplicationController
    before_action :authenticate_user!
    before_action :set_broadcast, only: %i[show edit update deliver schedule cancel test_send]
    after_action :verify_authorized

    rescue_from BetterTogether::BroadcastSender::Refused do |refusal|
      redirect_to broadcast_path(@broadcast, locale: I18n.locale), alert: refusal.message
    end

    def index
      authorize Broadcast
      @broadcasts = policy_scope(Broadcast).newest_first.includes(:community)
      @can_send_platform = policy(build_broadcast).create?
    end

    def show
      authorize @broadcast
      @manageable = policy(@broadcast).create?
    end

    def new
      @broadcast = build_broadcast
      authorize @broadcast
    end

    def create
      @broadcast = build_broadcast
      authorize @broadcast
      save_and_show(:new)
    end

    def edit
      authorize @broadcast
    end

    def update
      authorize @broadcast
      save_and_show(:edit)
    end

    def deliver
      authorize @broadcast
      return show_alert(t('better_together.broadcasts.refused.confirm')) unless params[:confirm] == '1'

      sender.send_now
      show_notice(:sending)
    end

    def schedule
      authorize @broadcast, :deliver?
      return show_alert(t('better_together.broadcasts.refused.confirm')) unless params[:confirm] == '1'

      sender.schedule(params[:scheduled_at].presence && Time.zone.parse(params[:scheduled_at]))
      show_notice(:scheduled)
    end

    def cancel
      authorize @broadcast
      sender.cancel
      show_notice(:canceled)
    end

    def test_send
      authorize @broadcast
      sender.test
      show_notice(:test_sent)
    end

    private

    def set_broadcast
      @broadcast = BetterTogether::Broadcast.for_platform(Current.platform).find(params[:id])
    end

    def build_broadcast
      community = community_from_params
      BetterTogether::Broadcast.new(platform: Current.platform, community:, sender: helpers.current_person,
                                    kind: community ? 'community_announcement' : 'platform_update')
    end

    def community_from_params
      id = params[:community_id].presence
      id && policy_scope(BetterTogether::Community).find(id)
    end

    def save_and_show(form)
      @broadcast.assign_attributes(broadcast_params)
      return show_notice(:saved) if @broadcast.save

      render form, status: :unprocessable_entity
    end

    def broadcast_params
      texts = I18n.available_locales.flat_map { |locale| ["subject_#{locale}", "body_#{locale}"] }
      attributes = params.require(:broadcast).permit(:kind, *texts, community_ids: [], person_ids: [])
      audience = { 'community_ids' => attributes.delete(:community_ids), 'person_ids' => attributes.delete(:person_ids) }
      attributes.to_h.merge(audience: pickable(audience))
    end

    # Only communities and people the sender can already see may be picked.
    def pickable(audience)
      {
        'community_ids' => picker.communities.where(id: Array(audience['community_ids'])).map(&:id),
        'person_ids' => picker.people.where(id: Array(audience['person_ids'])).map(&:id)
      }
    end

    def picker
      BetterTogether::BroadcastPicker.new(@broadcast, pundit_user)
    end
    helper_method :picker

    def sender
      BetterTogether::BroadcastSender.new(@broadcast, by: helpers.current_person)
    end

    def show_notice(key)
      redirect_to broadcast_path(@broadcast, locale: I18n.locale),
                  notice: t("better_together.broadcasts.notices.#{key}")
    end

    def show_alert(message)
      redirect_to broadcast_path(@broadcast, locale: I18n.locale), alert: message
    end
  end
end
