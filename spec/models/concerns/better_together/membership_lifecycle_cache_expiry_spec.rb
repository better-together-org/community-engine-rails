# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::MembershipLifecycle, 'permission cache expiry' do # rubocop:disable RSpec/DescribeMethod,RSpec/SpecFilePathFormat
  include ActiveJob::TestHelper

  let(:job) { BetterTogether::ExpireMemberPermissionCacheJob }
  let(:starts_at) { 1.day.from_now.change(usec: 0) }
  let(:ends_at) { 2.days.from_now.change(usec: 0) }

  { 'community' => :better_together_person_community_membership,
    'platform' => :better_together_person_platform_membership }.each do |label, factory|
    context "with a #{label} membership" do
      it 'schedules an expiry just after a future start and a future end', :aggregate_failures do
        record = create(factory, starts_at:, ends_at:)

        expect(job).to have_been_enqueued.with(record.member_id).at(starts_at + 1.second)
        expect(job).to have_been_enqueued.with(record.member_id).at(ends_at + 1.second)
      end

      it 'schedules when an end date is added later' do
        record = create(factory)
        clear_enqueued_jobs

        record.update!(ends_at:)

        expect(job).to have_been_enqueued.with(record.member_id).at(ends_at + 1.second).once
      end

      it 'still schedules when the record is saved again in the same transaction' do
        record = nil

        ActiveRecord::Base.transaction do
          record = create(factory, ends_at:)
          record.update!(ended_reason: 'planned')
        end

        expect(job).to have_been_enqueued.with(record.member_id).at(ends_at + 1.second).once
      end

      it 'schedules nothing when the transaction rolls back' do
        ActiveRecord::Base.transaction(requires_new: true) do
          create(factory, ends_at:)
          raise ActiveRecord::Rollback
        end

        expect(job).not_to have_been_enqueued
      end

      it 'schedules nothing for a term without future dates' do
        create(factory, starts_at: 2.days.ago, ends_at: 1.day.ago)

        expect(job).not_to have_been_enqueued
      end
    end
  end

  it 'expires the cached permissions when run' do
    person = create(:better_together_person)
    allow(BetterTogether::Person).to receive(:find_by).with(id: person.id).and_return(person)
    allow(person).to receive(:expire_permission_cache!)

    job.perform_now(person.id)

    expect(person).to have_received(:expire_permission_cache!)
  end

  it 'sends no activation or role change notice when asked to skip them' do
    record = create(:better_together_person_community_membership, status: 'pending')
    record.skip_notifications = true
    allow(BetterTogether::MembershipNotificationService).to receive(:new)

    record.update!(status: 'active', role: create(:better_together_role, :community_role))

    expect(BetterTogether::MembershipNotificationService).not_to have_received(:new)
  end
end
