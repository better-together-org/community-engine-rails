# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'What naming people costs while names are protected', :no_auth do
  let(:locale) { I18n.default_locale }
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:post_record) { create(:better_together_post, privacy: 'public', published_at: 1.day.ago) }

  before do
    platform.update!(privacy: 'public', feature_gate_rollouts: { 'public_profiles' => 'stable' })
    Current.platform = platform
  end

  def comment_by_a_new_person
    author = create(:better_together_user, :confirmed).person
    create(:comment, commentable: post_record, creator: author, content: 'A remark')
  end

  def account_queries
    count = 0
    counter = lambda do |*, payload|
      count += 1 if payload[:sql].match?(/\ASELECT.*FROM "better_together_users"/)
    end
    ActiveSupport::Notifications.subscribed(counter, 'sql.active_record') do
      get better_together.post_path(post_record, locale:)
    end
    expect(response).to have_http_status(:ok)
    count
  end

  it 'loads the accounts behind a comment list once, however many people commented' do
    2.times { comment_by_a_new_person }
    few = account_queries
    4.times { comment_by_a_new_person }

    expect(account_queries).to eq(few)
  end

  # Commit callbacks only run outside the transaction cleaning strategy, which :js switches off.
  it 'clears cached names when a choice changes, not when a related record touches the person', :js do
    person = create(:better_together_person)
    stamps = []
    allow(BetterTogether::PersonIdentity).to receive(:expire_cache_stamp) { stamps << :expired }

    person.touch
    person.update!(theme: nil, color_mode: 'dark')
    expect(stamps).to be_empty

    BetterTogether::Person.transaction do
      person.update!(anonymous_credits: true)
      BetterTogether::Person.find(person.id).touch
    end
    expect(stamps.size).to eq(1)

    person.reload.update!(name: 'A New Name')
    person.update!(privacy: 'community')
    expect(stamps.size).to be >= 3
  end
end
