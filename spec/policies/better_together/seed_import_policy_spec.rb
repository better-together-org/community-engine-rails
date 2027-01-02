# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::SeedImportPolicy do
  let(:platform) { create(:better_together_platform) }
  let(:record) { create(:better_together_seed_import, platform:) }
  let(:operator) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:member) { create(:better_together_user, :confirmed) }

  def build_wizard(completed: false)
    BetterTogether::NewPlatformSetupWizardBuilder.build(platform:, success_path: '/', success_message: 'Done.')
    return unless completed

    BetterTogether::Wizard.for_platform(platform)
                          .find_by(identifier: BetterTogether::NewPlatformSetupWizardBuilder::IDENTIFIER)
                          .update!(current_completions: 1, last_completed_at: Time.current)
  end

  it 'denies visitors and ordinary members', :aggregate_failures do
    build_wizard

    expect(described_class.new(nil, record).show?).to be false
    expect(described_class.new(member, record).update?).to be false
  end

  it 'lets the provisioning operator in while the platform is being set up' do
    build_wizard

    expect(described_class.new(operator, record).update?).to be true
  end

  it 'keeps the operator out once setup is finished' do
    build_wizard(completed: true)

    expect(described_class.new(operator, record).update?).to be false
  end

  it 'never lists imports across platforms' do
    record

    expect(described_class::Scope.new(operator, BetterTogether::SeedImport.all).resolve).to be_empty
  end
end
