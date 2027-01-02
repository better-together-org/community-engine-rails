# frozen_string_literal: true

module BetterTogether
  # The list counterpart of HeldContentPolicy, prepended into the policy's Scope. A separate module,
  # so that a policy inheriting from a prepended one still finds its own Scope.
  module HeldContentScope
    def resolve
      relation = super
      relation.klass.without_held(relation, except_author: agent)
    end
  end
end
