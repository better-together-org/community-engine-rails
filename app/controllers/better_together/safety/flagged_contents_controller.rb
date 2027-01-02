# frozen_string_literal: true

module BetterTogether
  module Safety
    # The flagged text behind an automated case: read on request and logged, then released or upheld.
    class FlaggedContentsController < ApplicationController
      before_action :authenticate_user!
      before_action :set_safety_case
      after_action :verify_authorized

      def reveal
        authorize @safety_case, :show?
        @flagged_text = review.reveal
        response.headers['Cache-Control'] = 'no-store'
      end

      def release
        authorize @safety_case, :decide?
        return redirect_to_case('released') if review.release

        redirect_to_case(@safety_case.report.held_at ? 'upheld_held' : 'upheld_visible', :alert)
      end

      def uphold
        authorize @safety_case, :decide?
        review.uphold
        redirect_to_case('upheld')
      end

      private

      def set_safety_case
        @safety_case = policy_scope(BetterTogether::Safety::Case).find(params[:case_id])
        raise ActiveRecord::RecordNotFound unless @safety_case.report.source_monitoring?
      end

      def review
        BetterTogether::ContentMonitoring::Review.new(@safety_case, current_user.person)
      end

      def redirect_to_case(outcome, type = :notice)
        redirect_to safety_case_path(@safety_case, locale: I18n.locale),
                    flash: { type => t("better_together.monitoring_rules.review.#{outcome}") }, status: :see_other
      end
    end
  end
end
