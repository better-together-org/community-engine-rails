# frozen_string_literal: true

module BetterTogether
  module Content
    # The offices of a governing body, what each is responsible for and who holds it.
    class GovernanceOfficesBlock < Block
      include ::BetterTogether::Content::GoverningBodyBlock

      def self.extra_permitted_attributes
        super + %i[body_id]
      end
    end
  end
end
