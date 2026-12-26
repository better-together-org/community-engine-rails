# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Rich replies and reply-to', :accessibility, :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }

  let(:pixel) do
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=='
  end

  let(:password) { 'SecureTest123!@#' }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let!(:author) { member }
  let!(:reader) { member }
  let!(:post_record) do
    create(:better_together_post, platform:, community:, privacy: 'public', title: 'Garden plans',
                                  creator: author.person, published_at: 1.day.ago)
  end

  # The host platform keeps its rollouts between examples.
  before do
    Current.platform = platform
    switch_rich_replies('off')
  end

  after do
    switch_rich_replies('off')
    Current.platform = nil
  end

  def member
    user = create(:better_together_user, :confirmed, password:)
    grant_content_publishing_agreement(user.person)
    user
  end

  def switch_rich_replies(rollout = 'stable')
    platform.update!(feature_gate_rollouts: platform.feature_gate_rollouts.to_h.merge('rich_replies' => rollout))
  end

  def open_post(user)
    Capybara.reset_sessions!
    capybara_sign_in_user(user.email, password)
    visit better_together.post_path(post_record, locale:)
    expect(page).to have_css('.comments-section')
  end

  def expect_no_axe_violations
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  def write_rich(html)
    expect(page).to have_css('#new_comment trix-editor')
    page.execute_script("document.querySelector('#new_comment trix-editor').editor.loadHTML(arguments[0])", html)
  end

  def post_reply
    click_button I18n.t('better_together.comments.form.submit', default: 'Post comment')
  end

  it 'AC-F10 keeps formatting and drops unsafe content', :aggregate_failures do
    switch_rich_replies
    open_post(reader)
    expect_no_axe_violations
    write_rich('<div>I have <strong>beans</strong></div>')
    post_reply

    expect(page).to have_css('.comment-body strong', text: 'beans')
    reply = BetterTogether::Comment.sole
    expect(reply.content).to eq('I have beans')

    reply.update!(rich_content: '<div onclick="alert(1)">Safe</div><script>alert(1)</script>')
    visit better_together.post_path(post_record, locale:)
    expect(page).to have_css('.comment-body', text: 'Safe')
    expect(page).to have_no_css('.comment-body script, .comment-body [onclick]', visible: :all)
  end

  it 'AC-F10 shows an image in a reply, accessibly', :aggregate_failures do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(Base64.decode64(pixel)), filename: 'seedling.png',
                                                  content_type: 'image/png')
    create(:comment, commentable: post_record, creator: author.person, platform:, content: nil,
                     rich_content: %(<div>Look</div><action-text-attachment sgid="#{blob.attachable_sgid}"></action-text-attachment>))
    switch_rich_replies
    open_post(reader)

    expect(page).to have_css('.comment-body figure img')
    expect_no_axe_violations
  end

  it 'AC-F10 offers only plain replies while the gate is off', :aggregate_failures do
    open_post(reader)

    expect(page).to have_css('#new_comment textarea#comment_content')
    expect(page).to have_no_css('#new_comment trix-editor')
  end

  it 'AC-F11 shows which reply is answered and tells its author once', :aggregate_failures do
    first = create(:comment, commentable: post_record, creator: author.person, platform:, content: 'Who has seeds?')
    open_post(reader)
    within("##{first.anchor_id}") do
      find('.bt-content-actions__trigger').click
      click_link I18n.t('better_together.comments.answer')
    end
    expect(page).to have_css('#comment-answering', text: author.person.name)
    expect_no_axe_violations
    fill_in 'comment_content', with: 'I do'
    perform_enqueued_jobs { post_reply }

    expect(page).to have_css('.comment-in-reply-to', text: author.person.name)
    expect(BetterTogether::Comment.where(content: 'I do').sole.reply_to).to eq(first)
    titles = author.person.notifications.reload.map { |note| note.event.title }
    expect(titles).to eq([I18n.t('better_together.notifications.comment_added.answered_title',
                                 commenter_name: reader.person.name)])
  end

  it 'AC-F11 nests answers under what they answer, and lets a thread be collapsed', :aggregate_failures do
    first = create(:comment, commentable: post_record, creator: author.person, platform:, content: 'Who has seeds?')
    answer = create(:comment, commentable: post_record, creator: reader.person, platform:, content: 'I do',
                              reply_to: first)
    create(:comment, commentable: post_record, creator: author.person, platform:, content: 'Which ones?',
                     reply_to: answer)
    other = create(:comment, commentable: post_record, creator: author.person, platform:, content: 'New subject')
    open_post(reader)
    first_thread = "##{ActionView::RecordIdentifier.dom_id(first, :thread)}"

    expect(page).to have_css("#{first_thread} ##{answer.anchor_id}")
    expect(page).to have_css("#{first_thread} .comment-replies .comment-replies .comment-body", text: 'Which ones?')
    expect(page).to have_no_css("#{first_thread} ##{other.anchor_id}")
    expect(page).to have_css("#{first_thread} > .comment-replies > summary [data-reply-count]", text: '2')
    expect_no_axe_violations

    find("#{first_thread} > .comment-replies > summary").click
    expect(page).to have_no_text('Which ones?')
    expect(page).to have_css("#{first_thread} > .comment-replies > summary",
                             text: I18n.t('better_together.comments.show_replies'))
    expect(page).to have_text('New subject')
    expect_no_axe_violations

    find("#{first_thread} > .comment-replies > summary").send_keys(:enter)
    expect(page).to have_text('Which ones?')
  end

  it 'AC-F11 keeps a thread and its answers when a late live copy of it arrives', :aggregate_failures do
    first = create(:comment, commentable: post_record, creator: author.person, platform:, content: 'Who has seeds?')
    create(:comment, commentable: post_record, creator: reader.person, platform:, content: 'I do', reply_to: first)
    open_post(reader)
    thread_id = ActionView::RecordIdentifier.dom_id(first, :thread)

    page.execute_script(<<~JS, first.thread_stream_target, thread_id)
      const late = `<li id="${arguments[1]}" class="comment-thread">late copy</li>`
      const fresh = '<li id="thread_fresh" class="comment-thread">fresh reply</li>'
      for (const item of [late, fresh]) {
        window.Turbo.renderStreamMessage(
          `<turbo-stream action="append_once" target="${arguments[0]}"><template>${item}</template></turbo-stream>`)
      }
    JS

    expect(page).to have_css('#thread_fresh')
    expect(page).to have_no_text('late copy')
    expect(page).to have_text('I do')
  end

  it 'AC-F12 shows an older plain reply as before' do
    create(:comment, commentable: post_record, creator: author.person, platform:, content: "Line one\nLine two")
    switch_rich_replies
    open_post(reader)

    expect(page).to have_css('.comment-body p br', visible: :all)
  end

  it 'AC-S1 lets another member report a rich reply' do
    reply = create(:comment, commentable: post_record, creator: author.person, platform:,
                             rich_content: '<div><em>Reportable words</em></div>')
    open_post(reader)
    within("##{reply.anchor_id}") do
      find('.bt-content-actions__trigger').click
      click_link 'Report'
    end

    expect(page).to have_current_path(%r{reports/new})
  end
end
