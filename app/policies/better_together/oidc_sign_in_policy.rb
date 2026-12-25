# frozen_string_literal: true

module BetterTogether
  # Access-contract face of Oidc::Eligibility: the record is the client being signed in to.
  class OidcSignInPolicy < ApplicationPolicy
    def sign_in?
      Oidc::Eligibility.refusal(user:, application: record, platform: Current.platform).nil?
    end
  end
end
