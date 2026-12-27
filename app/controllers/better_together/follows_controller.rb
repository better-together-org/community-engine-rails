# frozen_string_literal: true

module BetterTogether
  # Follow, stop following and mute. One action sets the person's choice for a target.
  class FollowsController < ApplicationController
    include BetterTogether::RetriesLostRace

    before_action :authenticate_user!

    def create
      retrying_lost_race { save_choice }
    end

    private

    def save_choice
      follow = BetterTogether::FollowChoice.new(
        current_user.person, params.permit(:followable_type, :followable_id, :community_id, :state)
      ).record
      authorize follow, follow.new_record? ? :create? : :update?

      result = follow.save ? :saved : :failed
      redirect_back_or_to(main_app.root_path, status: :see_other,
                                              flash: { flash_key(result) => t("better_together.follows.flash.#{result}") })
    end

    def flash_key(result)
      result == :saved ? :notice : :alert
    end
  end
end
