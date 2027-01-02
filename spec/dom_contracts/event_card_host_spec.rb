# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Event card host DOM contract', :no_auth, type: :request do # rubocop:disable RSpec/DescribeClass
  it 'links each host once by name and hides the repeated written list from screen readers', :aggregate_failures do
    community = create(:better_together_community, privacy: 'public', name: 'Harbour Growers')
    event = create(:better_together_event, privacy: 'public', starts_at: 3.days.from_now,
                                           ends_at: 3.days.from_now + 2.hours,
                                           event_hosts_attributes: [{ host_type: 'BetterTogether::Community',
                                                                      host_id: community.id }])

    get better_together.events_path(locale: I18n.default_locale)
    hosts = Nokogiri::HTML5(response.body).at_css("#event_#{event.id} .event-hosts")

    expect(hosts.css('.event-host a').map { |link| link.text.strip }).to eq(['Harbour Growers'])
    expect(hosts.at_css('.event-host a')['class']).to include('visually-hidden-focusable')
    expect(hosts.css('[aria-hidden="true"]').map(&:text)).to include('Harbour Growers')
  end
end
