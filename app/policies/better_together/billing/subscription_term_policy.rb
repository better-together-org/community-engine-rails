# frozen_string_literal: true

module BetterTogether
  module Billing
    # Pundit policy for Billing::SubscriptionTerm (a subscription).
    #
    # The payer manages their own subscriptions; a steward with billing authority sees the platform's. Changes Community Engine
    # makes itself (terms, plan, method, waive, grace, price) are refused when a processor renews the subscription, so the two
    # never disagree. Nobody creates, edits or removes one through a screen: a subscription is made by paying for it.
    class SubscriptionTermPolicy < OwnerPolicy
      # The signed-in person's own subscriptions list.
      def own? = user.present?
      def show? = payer?
      def cancel? = payer?
      def resume? = payer?
      def accept_agreements? = payer?
      def change_plan? = payer? && (renewed_here? || BetterTogether::Billing::Subscriptions::ProcessorPriceChange.new(record).available?)
      def change_method? = payer? && renewed_here?

      # Stewards.
      def index? = manage_billing?
      def subscriber? = manage_billing?
      def waive? = manage_billing? && renewed_here?
      def extend_grace? = manage_billing? && renewed_here?
      def steward_cancel? = manage_billing?
      def steward_resume? = manage_billing?
      def move_to_current_price? = manage_billing? && renewed_here?

      def create? = false
      def update? = false
      def destroy? = false

      private

      def renewed_here? = record.respond_to?(:local?) && record.local?

      def payer?
        person = user.respond_to?(:person) ? user.person : nil
        person.present? && record.respond_to?(:payer) && record.payer == person
      end
    end
  end
end
