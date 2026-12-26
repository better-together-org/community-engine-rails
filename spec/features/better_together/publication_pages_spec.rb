# frozen_string_literal: true

require 'rails_helper'

# AC-P1 (360 px, keyboard), AC-P2 (read from an article's page), AC-P13 (axe).
RSpec.describe 'Reading publications', :accessibility, :js, retry: 0 do
  let(:locale) { I18n.default_locale }
  let!(:records) { build_published_issue }
  let(:wcag) { %i[wcag2a wcag2aa wcag21a wcag21aa] }

  def resize(width, height) = page.current_window.resize_to(width, height)

  after { resize(1400, 1000) }

  def follow_by_keyboard(name)
    link = find_link(name, match: :first)
    link.send_keys(:enter)
  end

  def expect_accessible_and_fitting
    expect(page).to be_axe_clean.according_to(*wcag)
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
  end

  it 'browses from the list to an issue by keyboard at 360 px (AC-P1, AC-P13)' do
    resize(360, 800)
    visit better_together.publications_path(locale:)
    expect_accessible_and_fitting

    follow_by_keyboard('Field Notes')
    expect(page).to have_css('h1', text: 'Field Notes')
    expect_accessible_and_fitting

    follow_by_keyboard('Volume 4, 2025')
    expect(page).to have_css('h1', text: 'Volume 4, 2025')
    expect_accessible_and_fitting

    follow_by_keyboard('Autumn issue')
    expect(page).to have_css('h1', text: 'Autumn issue')
    expect_accessible_and_fitting
    expect(page).to have_no_text('Unreleased winter')
  end

  it "opens the reader at an article's start page (AC-P2, AC-P13)" do
    resize(1400, 1000)
    visit better_together.publication_issue_path('field-notes', 4, 2, locale:)
    expect(page).to have_css('.pdf-reader-block[data-ready="true"]')
    expect_accessible_and_fitting

    page_link = I18n.t('better_together.publications.page_number', number: 3)
    click_link page_link
    expect(page).to have_css('.pdf-reader-block__frame iframe[src$="#page=3"]')

    find('.pdf-reader-block__open').click
    click_link page_link
    expect(page).to have_css('.pdf-reader-block__frame iframe[src$="#page=3"]')
  end

  it 'follows a page link to the full-window viewer on a narrow screen (AC-P2)' do
    resize(360, 800)
    visit better_together.publication_issue_path('field-notes', 4, 2, locale:)
    expect(page).to have_css('.pdf-reader-block[data-ready="true"]')

    click_link I18n.t('better_together.publications.page_number', number: 3)

    expect(page).to have_current_path(/pdfjs.*#page=3|#page=3/, url: true)
  end

  %i[es fr uk].each do |other_locale|
    it "passes axe in #{other_locale} on the list and the issue (AC-P13)" do
      [better_together.publications_path(locale: other_locale),
       better_together.publication_issue_path('field-notes', 4, 2, locale: other_locale)].each do |path|
        visit path
        expect(page).to have_css('h1')
        expect(page).to be_axe_clean.according_to(*wcag)
      end
    end
  end

  it 'switches between overview and contributors by keyboard (AC-P13)' do
    visit better_together.publication_issue_path('field-notes', 4, 2, locale:)
    find('#publication-contributors-tab').send_keys(:enter)

    expect(page).to have_css('#publication-contributors.active .publication-contributor-group')
    expect_accessible_and_fitting
  end

  it 'stays readable in dark mode on each publication page (AC-P13)' do
    [better_together.publications_path(locale:), better_together.publication_path('field-notes', locale:),
     better_together.publication_volume_path('field-notes', 4, locale:),
     better_together.publication_issue_path('field-notes', 4, 2, locale:),
     better_together.search_path(locale:, q: 'Chanterelle'),
     better_together.person_path(records[:writer], locale:)].each do |path|
      visit path
      expect(page).to have_css('h1, main')
      page.execute_script("document.documentElement.setAttribute('data-bs-theme', 'dark')")
      expect(page).to be_axe_clean.according_to(*wcag)
      next unless page.has_css?('#publication-contributors-tab', wait: 0)

      find('#publication-contributors-tab').click
      expect(page).to have_css('#publication-contributors.active')
      expect(page).to be_axe_clean.according_to(*wcag)
    end
  end

  it 'says so, accessibly, when a publication has no issues (AC-P13)' do
    BetterTogether::PublicationIssue.find_each(&:destroy!)
    visit better_together.publication_path('field-notes', locale:)

    expect(page).to have_text(I18n.t('better_together.publications.no_issues'))
    expect_accessible_and_fitting
  end
end
