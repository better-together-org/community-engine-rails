# frozen_string_literal: true

module BetterTogether
  # For writes that find a row or make it: when two requests arrive at once, the loser of the unique
  # index runs again and finds the row the winner made.
  module RetriesLostRace
    private

    def retrying_lost_race
      yield
    rescue ActiveRecord::RecordNotUnique
      yield
    end
  end
end
