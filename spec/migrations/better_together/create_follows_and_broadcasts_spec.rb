# frozen_string_literal: true

require 'rails_helper'
require BetterTogether::Engine.root.join('db/migrate/20261224065712_create_better_together_broadcasts.rb')
require BetterTogether::Engine.root.join('db/migrate/20261224120500_create_better_together_follows.rb')

RSpec.describe 'Follow and broadcast migrations' do # rubocop:disable RSpec/DescribeClass
  include ActiveJob::TestHelper

  let(:connection) { ActiveRecord::Base.connection }

  def run(migration) = ActiveRecord::Migration.suppress_messages { migration.new.up }

  def schema_of(table)
    [connection.indexes(table).map(&:name).sort,
     connection.foreign_keys(table).map { |key| [key.column, key.to_table, key.on_delete] }.sort_by(&:first)]
  end

  { CreateBetterTogetherBroadcasts => :better_together_broadcasts,
    CreateBetterTogetherFollows => :better_together_follows }.each do |migration, table|
    it "completes a partly built #{table}" do
      complete = schema_of(table)
      connection.foreign_keys(table).each { |key| connection.remove_foreign_key(table, column: key.column) }
      connection.indexes(table).each { |index| connection.remove_index(table, name: index.name) }

      run(migration)

      expect(schema_of(table)).to eq(complete)
    end
  end

  it 'queues the notice for a post already scheduled at upgrade' do
    post = create(:better_together_post, published_at: 2.days.from_now)
    clear_enqueued_jobs

    expect { run(CreateBetterTogetherFollows) }
      .to have_enqueued_job(BetterTogether::FollowNoticeJob).with(post).at(be_within(1.second).of(post.published_at))
  end
end
