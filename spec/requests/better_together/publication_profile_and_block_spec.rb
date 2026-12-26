# frozen_string_literal: true

require 'rails_helper'

# AC-P8: a contributor's profile lists the work the viewer may see, the contributor index counts
# it, and a page block lists a publication's latest issues.
RSpec.describe 'Publication credits on profiles and pages', :no_auth do
  let(:locale) { I18n.default_locale }
  let!(:records) { build_published_issue }
  let(:publication) { records[:publication] }
  let(:writer) { records[:writer] }

  def profile
    get better_together.person_path(writer, locale:)
    Capybara.string(response.body)
  end

  def block_page(block)
    page = create(:better_together_page, privacy: 'public', published_at: 1.day.ago)
    page.page_blocks.create!(block:)
    get "/#{locale}/#{page.slug}"
    Capybara.string(response.body)
  end

  describe 'a profile' do
    let(:viewer) { create(:better_together_user, :confirmed) }

    before { login(viewer.email, viewer.password) }

    it 'lists the issue with the roles and the article (AC-P8)', :aggregate_failures do
      entry = profile.find('#contributions .profile-publication-credit')

      expect(entry).to have_link('Autumn issue')
      expect(entry.find('.profile-issue-roles').text).to include('Cover artist')
      expect(response.body).to include('Author: 1', 'Cover artist: 1')
      expect(entry.find('.profile-article-credits')).to have_link('Chanterelle season')
    end

    it 'leaves out the roles where contributor display is off', :aggregate_failures do
      BetterTogether::Platform.find_by(host: true).update!(contributors_display_visibility: 'off')

      entry = profile.find('#contributions .profile-publication-credit')

      expect(entry).to have_link('Autumn issue')
      expect(entry).to have_no_css('.profile-issue-roles')
    end

    it 'leaves out work in an issue the viewer may not read', :aggregate_failures do
      records[:issue].update!(published_at: nil)

      html = profile

      expect(html).to have_no_css('.profile-publication-credit')
      expect(html.text).not_to include('Chanterelle season', 'Autumn issue')
    end
  end

  it 'counts publication credits in the contributor index' do
    index = create(:content_people_block, people_filter: 'contributors', privacy: 'public')

    expect(block_page(index).text).to include('Ann Writer')
  end

  describe 'the issues block' do
    let(:block) { create(:content_publication_issues_block, publication:) }

    it 'shows published issues only, with a link to them all', :aggregate_failures do
      html = block_page(block)

      expect(html).to have_link('Autumn issue')
      expect(html).to have_no_text('Unreleased winter')
      expect(html).to have_css('a.publication-issues-block-all')
    end

    it 'puts a dated issue ahead of an older undated one' do
      create(:better_together_publication_issue, volume: records[:volume], number: 1, title: 'Undated old issue',
                                                 issue_date: nil, published_at: 3.years.ago)
      records[:issue].update!(issue_date: Date.current)
      block.update!(item_limit: 1)

      expect(block_page(block)).to have_link('Autumn issue')
    end

    it 'shows nothing of a publication the viewer may not open', :aggregate_failures do
      publication.update!(privacy: 'private')

      html = block_page(block)

      expect(html).to have_css('.publication-issues-block-empty')
      expect(html).to have_no_text('Autumn issue')
    end

    it 'does not reach a publication on another platform' do
      other = create(:better_together_platform, :public)
      block.update_columns(content_data: { 'publication_id' => create(:better_together_publication,
                                                                      community: create(:better_together_community,
                                                                                        platform: other)).id })

      expect(block_page(block)).to have_css('.publication-issues-block-empty')
    end
  end
end
