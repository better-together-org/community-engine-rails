# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the post author filter and calendar event lists: ids the docs screenshots rely on.
RSpec.describe 'Filter option visibility DOM contract', :as_user, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:person) { BetterTogether::User.find_by(email: 'user@example.test').person }

  it 'keeps the author filter under a stable id' do
    create(:better_together_post, privacy: 'public', published_at: 1.day.ago)

    get better_together.posts_path(locale: I18n.default_locale)
    doc = Nokogiri::HTML(response.body)

    expect(doc.at_css('#posts-filter-sidebar select#posts-author-ids[multiple]')).to be_present
    %w[posts-author-ids posts-privacy posts-order-by posts-per-page].each do |id|
      expect(doc.at_css("#posts-filter-sidebar label[for='#{id}']")).to be_present
      expect(doc.at_css("#posts-filter-sidebar select##{id}")).to be_present
    end
  end

  it 'keeps the calendar event lists under stable ids' do
    calendar = create(:better_together_calendar, creator: person)

    get better_together.calendar_path(calendar, locale: I18n.default_locale)
    doc = Nokogiri::HTML(response.body)

    expect(doc.css('#calendar-event-lists > div').map { |column| column['id'] })
      .to eq(%w[calendar-upcoming-events calendar-past-events])
  end
end
