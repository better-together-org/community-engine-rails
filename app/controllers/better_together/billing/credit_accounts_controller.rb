# frozen_string_literal: true

module BetterTogether
  module Billing
    # A steward picks a person (a search over this platform's members, see PeopleController), sees their credit, every
    # lot and entry, and can give credit from there (see CreditGrantsController).
    class CreditAccountsController < ApplicationController
      include OwnerScoped
      include PersonLookup

      after_action :verify_authorized

      def index
        authorize BetterTogether::Billing::CreditAccount, :index?
        @person_id = params[:person_id].to_s.strip
        @holder = find_platform_person(@person_id) if @person_id.present?
        @lookup_failed = @person_id.present? && @holder.nil?
        @accounts = listed_accounts
        @grant_currencies = Configuration.enabled_currencies(billing_owner)
        @grant_currency = Configuration.default_currency.presence_in(@grant_currencies) || @grant_currencies.first
      end

      def show
        @account = accounts.find(params[:id])
        authorize @account
        @lots = @account.lots.order(:created_at)
        @entries = @account.entries.includes(:lot, :actor).newest_first.limit(200)
      end

      private

      def accounts = billing_owner.billing_credit_accounts

      def listed_with_holders = accounts.includes(holder: :string_translations)

      # The found person's accounts, else the accounts that hold a balance.
      def listed_accounts
        return listed_with_holders.where(holder: @holder).order(:currency) if @holder

        listed_with_holders.where.not(balance_cents: 0).order(updated_at: :desc).limit(50)
      end
    end
  end
end
