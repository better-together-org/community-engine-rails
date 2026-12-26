# frozen_string_literal: true

require 'rails_helper'

# AC-P6 (refused for others), AC-P7 (roles), AC-P9 (the person typing is not credited), AC-P13 (axe).
RSpec.describe 'Crediting contributors on a post', :accessibility, :as_platform_manager, :js, retry: 0 do
  include ActionView::RecordIdentifier

  let(:locale) { I18n.default_locale }
  let(:host_platform) { BetterTogether::Platform.find_by(host: true) }
  let!(:photographer) { create(:better_together_person, name: 'Pat Lensworth', privacy: 'public') }
  let!(:post_record) { create(:better_together_post, platform: host_platform, privacy: 'public') }

  def fieldset
    "##{dom_id(post_record, :contributors)}"
  end

  # SlimSelect puts its dropdown at the end of the body, tied to its control by data-id.
  def open_person_list(entry)
    main = entry.find('[data-better_together--contribution-assignments-target="personWrapper"] .ss-main')
    main.click
    page.document.find(".ss-content[data-id='#{main['data-id']}']")
  end

  it 'credits a searched person as photographer with page numbers (AC-P7, AC-P9)' do
    visit better_together.edit_post_path(post_record, locale:)
    before_ids = post_record.contributions.reload.map(&:author_id)

    within(fieldset) do
      click_button I18n.t('better_together.contributions.form.add')
      entry = all('.contribution-entry').last
      within(entry) do
        list = open_person_list(entry)
        list.find('.ss-search input').fill_in(with: 'Lensworth')
        list.find('.ss-option', text: 'Pat Lensworth').click
        select I18n.t('better_together.contributions.roles.photographer'), from: I18n.t('better_together.contributions.form.role')
        fill_in I18n.t('better_together.contributions.form.pages'), with: '12-15'
      end
    end

    expect(page).to be_axe_clean.within(fieldset).according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)

    first(:button, I18n.t('better_together.posts.save_post', default: 'Save Post')).click

    expect(page).to have_css('.alert', text: /updated/i)
    credits = post_record.contributions.reload
    expect(credits.find_by(author_id: photographer.id)).to have_attributes(role: 'photographer', pages: '12-15')
    expect(credits.map(&:author_id)).to match_array(before_ids + [photographer.id])
  end

  it 'keeps the saved contributor when the list is only opened and closed' do
    saved = post_record.contributions.first.author
    visit better_together.edit_post_path(post_record, locale:)

    entry = first("#{fieldset} .contribution-entry")
    list = open_person_list(entry)
    expect(list).to have_css('.ss-search input')
    page.send_keys(:escape)

    expect(entry.find('[data-better_together--contribution-assignments-target="personSelect"]', visible: :all).value)
      .to eq(saved.id)
  end

  it 'switches between the person search and the robot list' do
    visit better_together.edit_post_path(post_record, locale:)

    within(first("#{fieldset} .contribution-entry")) do
      choose I18n.t('better_together.contributions.form.robot')
      expect(page).to have_css('select[data-better_together--contribution-assignments-target="robotSelect"]:not([disabled])')
      expect(page).to have_css('select[data-better_together--contribution-assignments-target="personSelect"][disabled]',
                               visible: :all)
    end
  end
end
