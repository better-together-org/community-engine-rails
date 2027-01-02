# frozen_string_literal: true

require 'rails_helper'

# Reply by email and mail to support@ save inside a transaction.
RSpec.describe 'Support notices inside a transaction', :support_platforms do # rubocop:disable RSpec/DescribeClass
  include ActiveJob::TestHelper

  let(:support_request) { create(:better_together_support_request, platform: host, requester: member.person) }

  before { host_staff }

  def jobs_queued_before_commit
    ActiveRecord::Base.transaction do
      clear_enqueued_jobs
      yield
      enqueued_jobs.size
    end
  end

  it 'queues nothing for a reply until the commit', :aggregate_failures do
    message = support_request.messages.new(body: 'More detail', author: member.person)

    expect(jobs_queued_before_commit { BetterTogether::Support::ReplyCreator.new(message:).call }).to eq(0)
    expect(enqueued_jobs).not_to be_empty
  end

  it 'queues nothing for a new request until the commit', :aggregate_failures do
    request = build(:better_together_support_request, platform: host, requester: member.person)
    creator = BetterTogether::Support::RequestCreator.new(request:, body: 'Help')

    expect(jobs_queued_before_commit { creator.call }).to eq(0)
    expect(enqueued_jobs).not_to be_empty
  end
end
