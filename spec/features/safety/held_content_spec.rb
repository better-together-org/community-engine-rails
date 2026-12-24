# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Held content', :accessibility, :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:password) { 'SecureTest123!@#' }
  let(:manager) { find_or_create_test_user('manager@example.test', password, :platform_manager) }
  let(:writer) { create(:better_together_user, :confirmed, password:) }
  let(:member) { create(:better_together_user, :confirmed, password:) }
  let!(:post) do
    Current.platform = platform
    create(:better_together_monitoring_rule, platform:, kind: 'phrase', value: 'cheap pills', severity: 'high')
    create(:better_together_post, :published, :public, platform:, creator: writer.person, author: writer.person,
                                                       title: 'Get cheap pills')
  end
  let(:report) { BetterTogether::Report.holding.find_by!(reportable: post) }

  after { Current.platform = nil }

  def expect_no_axe_violations
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  def as(user)
    Capybara.reset_sessions!
    capybara_sign_in_user(user.email, password)
  end

  it 'AC-S5 shows a severe match to its writer only, and says so', :aggregate_failures do
    as(member)
    visit better_together.post_path(post, locale:)
    expect(page).to have_no_text('Get cheap pills')

    as(writer)
    visit better_together.post_path(post, locale:)
    expect(page).to have_css('.held-notice')
    expect(page).to have_text('Get cheap pills')
    expect_no_axe_violations
  end

  it 'AC-S4 reveals the flagged text to a reviewer, records it, and releases it', :aggregate_failures do
    as(manager)
    visit better_together.safety_case_path(report.safety_case, locale:)
    expect(page).to have_css('#safety-case-flagged-content')
    expect(page).to have_no_text('Get cheap pills')
    expect_no_axe_violations

    click_button I18n.t('better_together.monitoring_rules.review.reveal')
    expect(page).to have_css('#flagged-content-text', text: 'Get cheap pills')
    expect_no_axe_violations

    click_button I18n.t('better_together.monitoring_rules.review.release')
    expect(page).to have_text(I18n.t('better_together.monitoring_rules.review.released'))
    expect(report.safety_case.notes.count).to eq(2)

    as(member)
    visit better_together.post_path(post, locale:)
    expect(page).to have_text('Get cheap pills')
  end

  it 'AC-S4 upholds a flag and the content stays held', :aggregate_failures do
    as(manager)
    visit better_together.safety_case_path(report.safety_case, locale:)
    click_button I18n.t('better_together.monitoring_rules.review.reveal')
    click_button I18n.t('better_together.monitoring_rules.review.uphold')

    expect(page).to have_text(I18n.t('better_together.monitoring_rules.review.upheld'))
    expect(post.reload).to be_held
  end

  it 'AC-S5 shows the writer their own held reply, and no one else' do
    post.update!(title: 'Gardens')
    report.update!(held_at: nil)
    comment = create(:comment, commentable: post, platform:, creator: writer.person, content: 'cheap pills reply')

    as(writer)
    visit better_together.post_path(post, locale:)
    expect(page).to have_css("##{comment.anchor_id}", text: 'cheap pills reply')

    as(member)
    visit better_together.post_path(post, locale:)
    expect(page).to have_no_text('cheap pills reply')
  end

  it 'AC-X2 gives a member no way to read it through the case' do
    as(member)
    visit better_together.safety_case_path(report.safety_case, locale:)

    expect(page).to have_no_css('#safety-case-flagged-content')
  end
end
