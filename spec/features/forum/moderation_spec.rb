# frozen_string_literal: true

require 'rails_helper'

# Stakeholder criteria AC-F14 to AC-F17 and AC-S2: withdrawing words and keeping a thread healthy.
RSpec.describe 'Forum moderation', :js, :no_auth, :skip_host_setup, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:password) { 'SecureTest123!@#' }
  let(:author) { member }
  let(:reader) { member }
  let(:manager) { find_or_create_test_user('manager@example.test', password, :platform_manager) }
  let!(:post_record) do
    create(:better_together_post, title: 'Seed swap', platform:, community:, privacy: 'public',
                                  published_at: 1.day.ago)
  end
  let!(:reply) do
    create(:comment, commentable: post_record, creator: author.person, platform:, content: 'I have tomatoes')
  end

  before { Current.platform = platform }

  after { Current.platform = nil }

  def member
    user = create(:better_together_user, :confirmed, password:)
    create(:better_together_person_community_membership, joinable: community, member: user.person, status: 'active')
    grant_content_publishing_agreement(user.person)
    user
  end

  def open_post(user)
    Capybara.reset_sessions!
    capybara_sign_in_user(user.email, password)
    visit better_together.post_path(post_record, locale:)
    expect(page).to have_css("##{reply.anchor_id}")
  end

  def choose_reply_action(label)
    within("##{reply.anchor_id}") do
      find('.bt-content-actions__trigger').click
      click_link label
    end
  end

  def body
    find("##{reply.anchor_id}")
  end

  def expect_no_axe_violations
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  it 'AC-F14 lets the author edit a reply, marked as edited' do
    open_post(author)
    choose_reply_action(I18n.t('better_together.comments.edit'))
    within("##{reply.anchor_id}") do
      find('.comment-edit-form textarea').set('I have beans')
      find('.comment-save').click
    end

    expect(body).to have_css('.comment-body', text: 'I have beans')
    expect(body).to have_css('.comment-edited')
    expect_no_axe_violations
  end

  it 'AC-F14 leaves a placeholder when a reply is removed', :aggregate_failures do
    open_post(author)
    accept_confirm { choose_reply_action(I18n.t('better_together.comments.delete', default: 'Delete comment')) }

    expect(body).to have_css('.comment-removed')
    expect(body).to have_no_text('I have tomatoes')
    expect(reply.reload.content).to be_blank
    expect_no_axe_violations
  end

  it 'AC-F15 hides a reply from others and restores it', :aggregate_failures do
    open_post(manager)
    choose_reply_action(I18n.t('better_together.comments.hide'))
    expect(body).to have_css('.comment-hidden')

    Capybara.reset_sessions!
    capybara_sign_in_user(reader.email, password)
    visit better_together.post_path(post_record, locale:)
    expect(page).to have_css('.comments-section')
    expect(page).to have_no_text('I have tomatoes')

    open_post(author)
    expect(body).to have_css('.comment-hidden')
    expect(body).to have_text('I have tomatoes')
    expect_no_axe_violations

    open_post(manager)
    choose_reply_action(I18n.t('better_together.comments.restore'))
    expect(body).to have_no_css('.comment-hidden')
  end

  it 'AC-F16 stops replies on a locked topic, which its author cannot undo', :aggregate_failures do
    post_record.update!(creator: author.person)
    open_post(manager)
    find('.post-lock [type="submit"]').click
    expect(page).to have_css('.post-locked')

    open_post(author)
    expect(page).to have_css('#comments-locked')
    expect(page).to have_no_css('#new_comment')
    expect(page).to have_no_css('.post-unlock')
  end

  it 'AC-F17 lets a community organizer pin and unpin, and no one else', :aggregate_failures do
    open_post(reader)
    expect(page).to have_no_css('.post-pin')

    organizer = create(:better_together_user, :confirmed, password:)
    role = BetterTogether::Role.find_default('community_organizer', platform:)
    BetterTogether::PersonCommunityMembership.create!(joinable: community, member: organizer.person, role:,
                                                      status: 'active')
    open_post(organizer)
    find('.post-pin [type="submit"]').click
    expect(page).to have_css('.post-pinned')
    expect_no_axe_violations

    find('.post-unpin [type="submit"]').click
    expect(page).to have_no_css('.post-pinned')
  end

  it 'AC-S2 shows a safety reviewer the words as they were reported' do
    report = create(:report, reportable: reply, reporter: reader.person, platform:, category: 'harassment',
                             harm_level: 'low', requested_outcome: 'content_review', reason: 'Unkind')
    reply.update!(content: 'Nothing to see')

    capybara_sign_in_user(manager.email, password)
    visit better_together.safety_case_path(report.safety_case, locale:)

    expect(page).to have_css('#safety-case-evidence .safety-case-evidence-entry', text: 'I have tomatoes')
    expect_no_axe_violations
  end
end
