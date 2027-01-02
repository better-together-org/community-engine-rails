# frozen_string_literal: true

require 'rails_helper'

# Replies made by the form, the API and email all land on the same page under the same rules.
RSpec.describe 'Replies from the web, the API and email (AC-F13)', :js, :no_auth, retry: 0 do
  let(:platform) { configure_host_platform }
  let(:user) { create(:better_together_user, :confirmed, password: 'SecureTest123!@#') }
  let!(:topic) { create(:better_together_post, platform:, privacy: 'public', published_at: 1.day.ago) }

  before { grant_content_publishing_agreement(user.person) }

  def api_reply(content)
    Current.set(platform:, person: user.person) do
      BetterTogether::ReplyCreator.new(commentable: topic, user:, content:).call
    end
  end

  def visit_topic
    capybara_sign_in_user(user.email, 'SecureTest123!@#')
    visit better_together.post_path(topic, locale: I18n.default_locale)
  end

  it 'shows a reply made through the shared service and passes the accessibility check', :aggregate_failures do
    api_reply('A reply from elsewhere')
    visit_topic

    expect(page).to have_text('A reply from elsewhere')
    expect(page).to be_axe_clean.within('main').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  it 'offers no form and takes no reply once replies are turned off', :aggregate_failures do
    topic.create_comment_config!(permission: 'disabled')
    visit_topic

    expect(page).to have_no_css('form[action*="comments"]')
    expect { api_reply('Too late') }.to raise_error(Pundit::NotAuthorizedError)
  end
end
