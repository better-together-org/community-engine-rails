# frozen_string_literal: true

require 'rails_helper'

# A report nobody filed belongs to nobody: only safety reviewers see it (AC-S3, AC-X2).
RSpec.describe BetterTogether::ReportPolicy do
  let!(:platform) { configure_host_platform }
  let!(:flag) do
    create(:report, source: 'monitoring', reporter: nil, reportable: create(:comment, platform:), platform:)
  end

  def visibility_for(user)
    Current.platform = platform
    [described_class.new(user, flag).show?, described_class::Scope.new(user, BetterTogether::Report).resolve.include?(flag)]
  end

  it 'is closed to members, and to a signed-in account with no person', :aggregate_failures do
    expect(visibility_for(create(:better_together_user, :confirmed))).to eq([false, false])
    expect(visibility_for(BetterTogether::User.new)).to eq([false, false])
  end

  it 'is open to safety reviewers' do
    manager = find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager)

    expect(visibility_for(manager)).to eq([true, true])
  end
end
