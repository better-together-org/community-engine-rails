# frozen_string_literal: true

require 'rails_helper'

# Longer lists and threads must not cost more queries per row.
RSpec.describe 'Support query budget', :as_platform_manager, :support_platforms do
  let(:locale) { I18n.default_locale }
  let!(:support_request) { create(:better_together_support_request, platform: host, requester: member.person) }

  def query_count(path)
    seen = []
    counter = lambda do |_name, _start, _finish, _id, payload|
      next if payload[:cached] || %w[SCHEMA TRANSACTION].include?(payload[:name])

      seen << payload[:sql] unless payload[:sql].match?(/\A\s*(BEGIN|COMMIT|SAVEPOINT|RELEASE|INSERT)/)
    end
    ActiveSupport::Notifications.subscribed(counter, 'sql.active_record') { get path }
    expect(response).to have_http_status(:ok)
    seen.size
  end

  def add_message
    create(:better_together_support_message, support_request:, author: create(:better_together_user).person).tap do |m|
      m.files.attach(io: StringIO.new('note'), filename: 'note.txt', content_type: 'text/plain')
    end
  end

  def growth(path)
    query_count(path) # warm caches
    few = query_count(path)
    yield
    query_count(path) - few
  end

  it 'lists the queue without extra queries per request' do
    added = growth(better_together.support_queue_path(locale:)) do
      5.times do
        person = create(:better_together_user).person
        create(:better_together_support_request, platform: host, requester: person, assignee: person)
      end
    end

    expect(added).to be <= 2
  end

  it 'shows a thread without extra queries per message or file' do
    add_message
    added = growth(better_together.support_queue_item_path(support_request, locale:)) { 5.times { add_message } }

    expect(added).to be <= 2
  end
end
