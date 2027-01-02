# frozen_string_literal: true

require 'rails_helper'

# AC-P4 (an issue in one form), AC-P5 (clear errors), AC-P13 (axe on every form).
RSpec.describe 'Managing publications', :accessibility, :as_platform_manager, :js, retry: 0 do
  let(:locale) { I18n.default_locale }
  let(:host) { BetterTogether::Platform.find_by(host: true) }
  let(:wcag) { %i[wcag2a wcag2aa wcag21a wcag21aa] }
  let!(:photographer) { create(:better_together_person, name: 'Pat Lensworth', privacy: 'public') }
  let!(:publication) do
    create(:better_together_publication, title: 'Field Notes', identifier: 'field-notes',
                                         community: host.community)
  end
  let!(:volume) { create(:better_together_publication_volume, publication:, number: 4, year: 2025) }

  before { grant_content_publishing_agreement(BetterTogether::User.find_by!(email: 'manager@example.test').person) }

  after { page.current_window.resize_to(1400, 1000) }

  def label(key) = I18n.t("better_together.publications.form.#{key}")

  def expect_accessible
    expect(page).to be_axe_clean.according_to(*wcag)
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
  end

  def add_article(title, page_number)
    find('.publication-article-add').click
    row = all('.publication-article-row').last
    within(row) do
      fill_in label(:article_title), with: title
      fill_in label(:start_page), with: page_number
      click_button I18n.t('better_together.contributions.form.add')
    end
    row
  end

  def choose_person(row, name)
    main = row.find('.contribution-entry [data-better_together--contribution-assignments-target="personWrapper"] .ss-main')
    main.click
    list = page.document.find(".ss-content[data-id='#{main['data-id']}']")
    list.find('.ss-search input').fill_in(with: name)
    list.find('.ss-option', text: name).click
  end

  it 'adds an issue with two contents rows and an author (AC-P4)' do
    visit better_together.new_publication_issue_path('field-notes', 4, locale:)
    expect_accessible

    fill_in label(:issue_number), with: 7
    fill_in 'publication_issue[title_en]', with: 'Winter issue'
    choose_person(add_article('Morels in spring', 2), 'Lensworth')
    boletes = add_article('Boletes', 5)
    boletes.find('.contribution-entry button[data-action$="#remove"]').click
    expect_accessible

    first('.publication-form-actions input[type=submit]').click

    expect(page).to have_css('h1', text: 'Winter issue', wait: 30)
    issue = volume.issues.find_by!(number: 7)
    expect(issue.articles.map(&:title)).to eq(['Morels in spring', 'Boletes'])
    expect(issue.articles.first.contributions.map(&:author)).to eq([photographer])
    expect_accessible
  end

  it 'says what is wrong and keeps the rows, at 360 px (AC-P5, AC-P13)' do
    create(:better_together_publication_issue, volume:, number: 2)
    page.current_window.resize_to(360, 800)
    visit better_together.new_publication_issue_path('field-notes', 4, locale:)
    fill_in label(:issue_number), with: 2
    add_article('Morels in spring', 2)

    first('.publication-form-actions input[type=submit]').click

    expect(page).to have_css('.publication-article-row input[value="Morels in spring"]')
    expect(page).to have_field(label(:issue_number), with: '2')
    expect_accessible
  end

  it 'offers to make a private file public, accessibly (AC-P13)' do
    issue = create(:better_together_publication_issue, volume:, number: 2,
                                                       upload: pdf_upload(host, 'private'))
    person = BetterTogether::User.find_by!(email: 'manager@example.test').person
    BetterTogether::Upload.where(id: issue.upload_id).update_all(creator_id: person.id)

    visit better_together.edit_publication_issue_path('field-notes', 4, 2, locale:)

    expect(page).to have_unchecked_field(label(:make_file_public))
    expect_accessible
  end

  it 'passes axe on the publication and volume forms (AC-P13)' do
    [better_together.new_publication_path(locale:), better_together.edit_publication_path('field-notes', locale:),
     better_together.new_publication_volume_path('field-notes', locale:),
     better_together.edit_publication_volume_path('field-notes', 4, locale:)].each do |path|
      visit path
      expect(page).to have_css('form .publication-form-actions')
      expect_accessible
    end
  end
end
