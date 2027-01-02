# frozen_string_literal: true

FactoryBot.define do
  factory :better_together_governance_meeting, class: 'BetterTogether::GovernanceMeeting',
                                               aliases: %i[governance_meeting] do
    body do
      community = create(:better_together_community, privacy: 'public')
      community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
    end
    event { association(:better_together_event, platform: body.platform) }
    kind { 'board' }
  end
end
