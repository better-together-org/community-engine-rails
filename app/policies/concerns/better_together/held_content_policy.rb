# frozen_string_literal: true

module BetterTogether
  # Prepended into the policy of a Holdable model: held records are readable only by their writer,
  # whatever roles the viewer has.
  module HeldContentPolicy
    def show?
      !withheld? && super
    end

    private

    def withheld?
      record.respond_to?(:withheld_from?) && record.withheld_from?(agent)
    end
  end
end
