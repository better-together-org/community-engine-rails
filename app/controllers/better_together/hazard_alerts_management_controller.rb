# frozen_string_literal: true

module BetterTogether
  # The hazard alert switches on the host dashboard's Weather tab, each behind a
  # confirm step. Host stewards only (HazardAlertsPolicy).
  class HazardAlertsManagementController < ApplicationController
    skip_third_party_tracking
    after_action :verify_authorized

    before_action :set_source, only: %i[confirm_source update_source]

    def confirm_feature
      authorize :hazard_alerts, :update?, policy_class: HazardAlertsPolicy
      return redirect_env_forced_off unless BetterTogether.hazard_alerts_enabled

      render_confirm('confirm_feature')
    end

    def update_feature
      authorize :hazard_alerts, :update?, policy_class: HazardAlertsPolicy
      return redirect_env_forced_off unless BetterTogether.hazard_alerts_enabled

      toggle(Current.host_platform, 'feature')
    end

    def confirm_source
      authorize @source, :update?
      render_confirm('confirm_source')
    end

    def update_source
      authorize @source, :update?
      toggle(@source, 'source', name: @source.display_name)
    end

    private

    def redirect_env_forced_off
      redirect_to host_dashboard_weather_path, status: :see_other,
                                               alert: t('host_dashboard.hazard_alerts.flash.env_forced_off')
    end

    def set_source
      @source = HazardAlerts::Source.find(params[:id])
    end

    def requested_enabled?
      ActiveModel::Type::Boolean.new.cast(params[:enabled]) ? true : false
    end

    def render_confirm(tab)
      @target_enabled = requested_enabled?
      @weather_tab = "hazard_alerts_#{tab}"
      render 'better_together/weather_management/show'
    end

    def toggle(record, notice_key, name: nil)
      result = HazardAlerts::StewardToggle.call(record, enabled: requested_enabled?, actor: helpers.current_person)
      state = result.after ? 'enabled' : 'disabled'
      key = result.changed? ? "#{notice_key}_#{state}" : 'unchanged'
      redirect_to host_dashboard_weather_path, status: :see_other,
                                               notice: t("host_dashboard.hazard_alerts.flash.#{key}", name:)
    end
  end
end
