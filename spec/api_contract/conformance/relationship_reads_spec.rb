# frozen_string_literal: true

require 'rails_helper'

# One real successful read per documented relationship operation, taken from the document itself.
RSpec.describe 'API contract conformance, relationship reads', :skip_host_setup, type: :request do
  let(:user) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:person) { user.person }
  let(:headers) { api_auth_headers(user) }
  let(:host) { BetterTogether::Platform.find_by(host: true) }

  before { configure_host_platform }

  def quota
    @quota ||= BetterTogether::Quota.create!(owner: person, quota_type: 'media_storage', limit: 100,
                                             period: 'cumulative', platform: host)
  end

  def record_for(source) # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength
    case source
    when 'authorships'
      post_record = create(:better_together_post, privacy: 'public', creator: person)
      BetterTogether::Authorship.create!(authorable: post_record, author: person, position: 9)
    when 'blocks' then create(:better_together_content_rich_text, privacy: 'public', creator: person)
    when 'communities' then create(:better_together_community, privacy: 'public', creator: person)
    when 'conversations' then create('better_together/conversation', creator: person)
    when 'events' then create(:better_together_event, creator: person, privacy: 'public')
    when 'joatu_agreements'
      create('better_together/joatu/agreement', offer: record_for('joatu_offers'), request: record_for('joatu_requests'))
    when 'joatu_offers' then create('better_together/joatu/offer', creator: person)
    when 'joatu_requests' then create('better_together/joatu/request', creator: person)
    when 'membership_requests' then create('better_together/joatu/membership_request', creator: person)
    when 'messages' then create('better_together/conversation', creator: person).messages.first
    when 'page_blocks'
      create(:better_together_page, privacy: 'public', published_at: 1.day.ago)
        .page_blocks.create!(block: record_for('blocks'), position: 1)
    when 'pages' then create(:better_together_page, privacy: 'public', published_at: 1.day.ago, creator: person)
    when 'people' then person
    when 'person_blocks' then create(:person_block, blocker: person)
    when 'person_community_memberships' then create(:better_together_person_community_membership, member: person)
    when 'posts' then create(:better_together_post, privacy: 'public', published_at: 1.day.ago, creator: person)
    when 'quota_balances' then BetterTogether::QuotaBalance.create!(quota:, period_key: 'all', consumed: 1)
    when 'quota_usages'
      BetterTogether::QuotaUsage.create!(quota:, owner: person, quota_type: 'media_storage', amount: 1, period_key: 'all',
                                         event: 'settle', idempotency_key: SecureRandom.uuid, platform: host)
    when 'short_links' then create(:better_together_short_link, creator: person)
    when 'uploads' then create(:better_together_upload, creator: person, privacy: 'public')
    when 'webhook_endpoints' then create(:better_together_webhook_endpoint, person:, platform: host)
    end
  end

  def attempt(path, url)
    get url, headers: headers
    "#{path}: #{response.status} #{response.body.first(150)}" unless response.status == 200
  rescue StandardError => e
    "#{path}: #{e.class} #{e.message.first(300)}"
  end

  # A savepoint per request, so one server error cannot fail the routes after it.
  def read_failure(path, url)
    failure = nil
    ActiveRecord::Base.transaction(requires_new: true) do
      failure = attempt(path, url)
      raise ActiveRecord::Rollback if failure
    end
    failure
  end

  document = YAML.safe_load_file(BetterTogether::ApiContract.document_path.to_s)
  reads = document.fetch('paths').keys.grep(%r{\A/api/v1/\w+/\{\w+\}/}).select { |path| document['paths'][path].key?('get') }

  reads.group_by { |path| path.split('/')[3] }.each do |source, paths|
    it "DOC-3 and DOC-4 reads the relationships of #{source} as documented, signed in only" do
      headers # signed-in user first, outside the per-request savepoints
      record = record_for(source)
      failures = paths.filter_map { |path| read_failure(path, path.sub(/\{\w+\}/, record.id.to_s)) }
      expect(failures).to be_empty, failures.join("\n")

      reset!
      get paths.first.sub(/\{\w+\}/, record.id.to_s)
      expect(response.status).to eq(401), "signed out: #{response.status} #{response.body.first(200)}"
    end
  end
end
