# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Category colours', :as_platform_manager, :js, retry: 0 do
  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let!(:category) { create(:category, platform:, name: 'Announcements', color: nil) }

  def expect_accessible
    expect(page).to be_axe_clean.within('main').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  def open_colour_field
    visit better_together.edit_category_path(category, locale:)
    expect(page).to have_css('#category_color_color_field[data-ready]', wait: 15)
  end

  def chip_colors
    find('.color-preview').native.style('background-color')
  end

  def save_category
    first('input[type=submit]').click
    expect(page).to have_text('successfully updated', wait: 10)
  end

  it 'lets an editor pick, type, preview, save and clear a colour (AC-F7)', :aggregate_failures do
    open_colour_field
    click_button 'Green'
    expect(page).to have_field('category_color', with: '#009E73')
    fill_in 'category_color', with: '#D55E00'
    expect(chip_colors).to include('213, 94, 0')
    expect_accessible

    save_category
    expect(category.reload.color).to eq('#D55E00')
    visit better_together.category_path(category, locale:)
    expect(page).to have_css('.category-chip[style*="#D55E00"]')

    open_colour_field
    uncheck 'category_color_enabled'
    save_category
    expect(category.reload.color).to be_blank
    visit better_together.category_path(category, locale:)
    expect(page).to have_css('.category-chip.text-bg-secondary')
  end

  it 'stays accessible on a phone (AC-X1)' do
    size = page.current_window.size
    page.current_window.resize_to(360, 800)
    open_colour_field

    expect_accessible
  ensure
    page.current_window.resize_to(*size) if size
  end

  it 'refuses a value that is not a colour (AC-F7)', :aggregate_failures do
    visit better_together.edit_category_path(category, locale:)
    fill_in 'category_color', with: 'blue'
    first('input[type=submit]').click

    expect(page).to have_current_path(/edit/)
    expect(category.reload.color).to be_blank
  end

  it 'shows the name on the colour, readably, on a post (AC-F6)', :aggregate_failures do
    category.update!(color: '#F0E442')
    post = create(:better_together_post, platform:, privacy: 'public', published_at: 1.day.ago)
    post.categories << category

    visit better_together.post_path(post, locale:)

    expect(page).to have_css('.category-chip[style*="#F0E442"][style*="#111111"]', text: 'Announcements')
    expect_accessible
  end

  it 'gives a member no way to change it (AC-F8)' do
    user = create(:better_together_user, :confirmed, password: 'SecureTest123!@#')
    Capybara.reset_sessions!
    capybara_sign_in_user(user.email, 'SecureTest123!@#')
    visit better_together.edit_category_path(category, locale:)

    expect(page).to have_no_field('category_color')
    expect(page).to have_no_css('#category_color_color_field')
  end
end
