# frozen_string_literal: true

namespace :better_together do
  namespace :profile_visibility do
    desc 'Read-only counts of admitted platform members by visibility, claimed and unclaimed, for a rollout decision'
    task report: :environment do
      BetterTogether::ProfileVisibility::Report.new.lines.each { |line| puts line }
    end
  end
end
