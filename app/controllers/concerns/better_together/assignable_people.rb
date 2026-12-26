# frozen_string_literal: true

module BetterTogether
  # The people the current person may pick to invite or add (PersonPolicy::AssignableScope).
  module AssignablePeople
    extend ActiveSupport::Concern

    included do
      helper_method :assignable_people_scope
    end

    private

    def assignable_people_scope
      policy_scope(BetterTogether::Person, policy_scope_class: BetterTogether::PersonPolicy::AssignableScope)
    end
  end
end
