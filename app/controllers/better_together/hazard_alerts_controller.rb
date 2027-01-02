# frozen_string_literal: true

module BetterTogether
  # The public alerts page and the polygons its map (and a settlement's) draws.
  class HazardAlertsController < ApplicationController
    after_action :verify_authorized

    before_action :require_feature

    def index
      authorize HazardAlerts::Alert
      @region = HazardAlerts::RegionAlerts.new(policy_scope(HazardAlerts::Alert))
      @settlements = covered_settlements
    end

    # GeoJSON for every current alert, or for one settlement's.
    def areas
      authorize HazardAlerts::Alert, :index?
      shapes = HazardAlerts::AreaCollection.new(area_alerts)
      expires_in 1.minute # only once found and allowed; feeds refresh every five
      render json: shapes, content_type: 'application/geo+json'
    end

    private

    def require_feature
      render_not_found unless HazardAlerts.enabled?
    end

    # The way from the alerts page to each place's own alerts.
    def covered_settlements
      covered = HazardAlerts::Coverage.where(source: HazardAlerts::Source.enabled).select(:settlement_id)
      policy_scope(Geography::Settlement).where(id: covered).to_a.sort_by { |settlement| settlement.name.to_s.downcase }
    end

    def area_alerts
      visible = policy_scope(HazardAlerts::Alert)
      return visible.without_area.includes(:source).to_a if params[:settlement_id].blank?

      settlement = Geography::Settlement.find(params[:settlement_id].to_s)
      authorize settlement, :show? # the same rule as the settlement's own page
      HazardAlerts::SettlementAlerts.new(settlement).alerts
    end
  end
end
