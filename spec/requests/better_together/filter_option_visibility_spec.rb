# frozen_string_literal: true

require 'rails_helper'

# Option lists and related-record lists must not name what the viewer cannot open.
RSpec.describe 'Filter and picker option visibility', :as_user do
  let(:person) { BetterTogether::User.find_by(email: 'user@example.test').person }
  let(:draft_author) { create(:better_together_person, name: 'Quietly Drafting', privacy: 'private') }
  let(:public_author) { create(:better_together_person, name: 'Openly Publishing', privacy: 'public') }

  def option_texts(selector)
    Nokogiri::HTML(response.body).css("#{selector} option").map { |option| option.text.strip }.join(' | ')
  end

  describe 'the posts author filter', :no_auth do
    before do
      create(:better_together_post, author: public_author, privacy: 'public', published_at: 1.day.ago)
      create(:better_together_post, author: draft_author, privacy: 'public', published_at: nil)
    end

    it 'names authors of visible posts only' do
      get better_together.posts_path(locale: I18n.default_locale)

      expect(option_texts('#posts-author-ids')).to include('Openly Publishing')
      expect(option_texts('#posts-author-ids')).not_to include('Quietly Drafting')
    end

    it 'leaves out authors of posts that hide their contributors' do
      hidden = create(:better_together_person, name: 'Uncredited Writer', privacy: 'public')
      create(:better_together_post, author: hidden, privacy: 'public', published_at: 1.day.ago,
                                    contributors_display_visibility: 'off')

      get better_together.posts_path(locale: I18n.default_locale)

      expect(option_texts('#posts-author-ids')).not_to include('Uncredited Writer')
    end
  end

  describe 'the contributor picker' do
    let(:post) do
      create(:better_together_post, author: person, creator: person, privacy: 'public', published_at: 1.day.ago)
    end
    let(:picker) { 'select[name*="contributions_attributes"][name$="[author_id]"]' }

    it 'keeps those already credited and names nobody else in the form' do
      public_author
      draft_author
      credited = create(:better_together_person, name: 'Already Credited', privacy: 'private')
      post.add_contributor(credited)

      get better_together.edit_post_path(post, locale: I18n.default_locale)

      expect(option_texts(picker)).to include('Already Credited')
      expect(option_texts(picker)).not_to include('Quietly Drafting')
    end

    it 'finds visible people only when searched' do
      post # crediting the signed-in person is what allows them to search
      public_author
      draft_author

      %w[Openly Quietly].each do |term|
        get better_together.resource_search_content_blocks_path(locale: I18n.default_locale),
            params: { resource_class: 'BetterTogether::Person', search: term }

        names = response.parsed_body.map { |option| option['text'] }.join(' | ')
        expect(names).not_to include('Quietly Drafting')
        expect(names).to include('Openly Publishing') if term == 'Openly'
      end
    end
  end

  describe 'a calendar' do
    let(:calendar) { create(:better_together_calendar, creator: person) }
    let(:open_event) { create(:better_together_event, :upcoming, name: 'Open Gathering', privacy: 'public') }
    let(:hidden_event) { create(:better_together_event, :upcoming, name: 'Closed Planning', privacy: 'private') }

    before do
      [open_event, hidden_event].each do |event|
        BetterTogether::CalendarEntry.create!(calendar:, event:, starts_at: event.starts_at, ends_at: event.ends_at,
                                              duration_minutes: 60)
      end
    end

    it 'lists only events the viewer may open' do
      get better_together.calendar_path(calendar, locale: I18n.default_locale)

      expect(response.body).to include('Open Gathering')
      expect(response.body).not_to include('Closed Planning')
    end

    it 'applies the same limit to the signed-in feed' do
      get better_together.feed_calendar_path(calendar, locale: I18n.default_locale, format: :ics)

      expect(response.body).to include('Open Gathering')
      expect(response.body).not_to include('Closed Planning')
    end
  end

  describe 'the page picker', :as_platform_manager do
    it 'keeps the linked page and leaves out other platforms' do
      elsewhere = create(:better_together_page, title: 'Elsewhere Page', platform: create(:better_together_platform))
      linked = create(:better_together_page, title: 'Linked Terms')
      agreement = create(:better_together_agreement, page: linked)

      get better_together.edit_agreement_path(agreement, locale: I18n.default_locale)

      expect(option_texts('select[name="agreement[page_id]"]')).to include('Linked Terms')
      expect(option_texts('select[name="agreement[page_id]"]')).not_to include(elsewhere.title)
    end
  end
end
