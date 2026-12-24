# frozen_string_literal: true

module BetterTogether
  module Safety
    # Safety reviewers' watch list for their platform.
    class MonitoringRulesController < ApplicationController
      before_action :authenticate_user!
      before_action :set_rule, only: %i[edit update destroy]
      after_action :verify_authorized

      def index
        authorize BetterTogether::MonitoringRule
        load_rules
        @rule = new_rule
      end

      def edit; end

      def create
        @rule = new_rule(rule_params)
        authorize @rule
        return redirect_to_list('created') if @rule.save

        load_rules
        render :index, status: :unprocessable_content
      end

      def update
        return redirect_to_list('updated') if @rule.update(rule_params)

        render :edit, status: :unprocessable_content
      end

      def destroy
        @rule.destroy!
        redirect_to_list('destroyed')
      end

      private

      def new_rule(attributes = {})
        BetterTogether::MonitoringRule.new(attributes).tap { |rule| rule.platform = Current.platform }
      end

      def set_rule
        @rule = policy_scope(BetterTogether::MonitoringRule).find(params[:id])
        authorize @rule
      end

      def load_rules
        @rules = policy_scope(BetterTogether::MonitoringRule).order(:kind, :value)
      end

      def rule_params
        params.require(:monitoring_rule).permit(*BetterTogether::MonitoringRule.permitted_attributes)
      end

      def redirect_to_list(change)
        redirect_to safety_monitoring_rules_path(locale: I18n.locale), status: :see_other,
                                                                       notice: t("better_together.monitoring_rules.#{change}")
      end
    end
  end
end
