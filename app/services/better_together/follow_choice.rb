# frozen_string_literal: true

module BetterTogether
  # The follow row a person's choice applies to, found or built, with the chosen state set. Screens and
  # API use this, then authorize it with FollowPolicy.
  class FollowChoice
    def initialize(person, attributes)
      @person = person
      @attributes = attributes.to_h.symbolize_keys
    end

    def record
      scope = BetterTogether::Follow.where(platform_id: platform.id, person_id: @person.id).of(target, community:)
      follow = scope.first || scope.new(followable: target, community:)
      follow.state = @attributes[:state].to_s
      follow
    end

    private

    def platform
      BetterTogether::PlatformRecordPolicy.resolve_current_platform
    end

    # Only types that opted into following are ever looked up.
    def target
      @target ||= begin
        type = BetterTogether::Followable.included_in_models.find { |model| model.name == @attributes[:followable_type] }
        raise ActiveRecord::RecordNotFound unless type

        type.find(@attributes[:followable_id])
      end
    end

    def community
      id = @attributes[:community_id].presence
      id && BetterTogether::Community.find(id)
    end
  end
end
