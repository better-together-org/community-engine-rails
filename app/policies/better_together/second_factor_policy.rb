# frozen_string_literal: true

module BetterTogether
  # A second factor belongs to one person. No role reads or changes another's; a reset is a separate, audited act.
  class SecondFactorPolicy < ApplicationPolicy
    def manage?
      user.present? && record.id == user.id
    end
  end
end
