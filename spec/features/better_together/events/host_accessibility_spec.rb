# frozen_string_literal: true

require 'rails_helper'

# The host named on an event card stays reachable and readable.
RSpec.describe 'Event card host accessibility', :accessibility, :js, :no_auth, retry: 0 do
  let(:community) { create(:better_together_community, privacy: 'public', name: 'Harbour Growers') }
  let!(:event) do
    create(:better_together_event, privacy: 'public', starts_at: 3.days.from_now, ends_at: 3.days.from_now + 2.hours,
                                   event_hosts_attributes: [{ host_type: 'BetterTogether::Community',
                                                              host_id: community.id }])
  end

  [[1280, 900], [390, 844]].each do |width, height|
    it "names the host and passes axe at #{width}px" do
      page.current_window.resize_to(width, height)
      visit events_path(locale: I18n.default_locale)

      expect(page).to have_link('Harbour Growers', href: community_path(community, locale: I18n.default_locale))
      # The host link shows itself when a keyboard user reaches it.
      expect(page).to have_css("#event_#{event.id} .event-host a.visually-hidden-focusable")
      expect(page).to be_axe_clean.within("#event_#{event.id}")
                                  .according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
    end
  end
end
