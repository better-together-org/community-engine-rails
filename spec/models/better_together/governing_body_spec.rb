# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::GoverningBody do
  let(:organisation) { create(:better_together_community) }
  let(:board) { create(:better_together_community).becomes!(described_class).tap(&:save!) }

  def office_roles(platform)
    BetterTogether::Role.where(platform:, resource_type: described_class.name)
  end

  it 'belongs to the community it governs' do
    board.update!(governed_community: organisation)

    expect(organisation.governing_bodies).to contain_exactly(board)
  end

  it 'cannot govern itself or another governing body' do
    other = create(:better_together_community).becomes!(described_class).tap(&:save!)

    [board, other].each do |target|
      board.governed_community = target
      expect(board).not_to be_valid
    end
  end

  it "cannot govern another platform's community" do
    board.governed_community = create(:better_together_community, platform: create(:better_together_platform))

    expect(board).not_to be_valid
  end

  it 'survives the deletion of the community it governs' do
    board.update!(governed_community: organisation)

    organisation.destroy!

    expect(described_class.find(board.id).governed_community_id).to be_nil
  end

  it 'offers its offices beside community roles, from its own platform only', :aggregate_failures do
    BetterTogether::AccessControlBuilder.seed_data(platform: board.platform)
    offered = board.assignable_roles.map(&:identifier)

    expect(offered).to include('governing_body_director', 'community_member')
    expect(organisation.assignable_roles.map(&:identifier)).not_to include('governing_body_director')
    expect(board.assignable_roles.map(&:platform_id).uniq).to eq([board.platform_id])
  end

  describe 'office roles' do
    let(:platform) { BetterTogether::Platform.find_by(host: true) }

    before { BetterTogether::AccessControlBuilder.seed_data(platform:) }

    it 'are seeded with no permissions, apart from the records keeper' do
      offices = office_roles(platform).where.not(identifier: 'governing_body_records_keeper')
      keeper = office_roles(platform).find_by!(identifier: 'governing_body_records_keeper')

      expect(offices.count).to eq(5)
      expect(BetterTogether::RoleResourcePermission.where(role_id: offices)).to be_empty
      expect(keeper.resource_permissions.map(&:identifier)).to eq(['manage_governance'])
    end

    it 'can be held on a governing body but not on an ordinary community' do
      role = office_roles(platform).find_by!(identifier: 'governing_body_secretary')
      member = create(:better_together_person)

      expect(BetterTogether::PersonCommunityMembership.new(joinable: board, member:, role:)).to be_valid
      expect(BetterTogether::PersonCommunityMembership.new(joinable: organisation, member:, role:)).not_to be_valid
    end

    it 'are restored by the data migration, once' do
      require BetterTogether::Engine.root.join('db/migrate/20261226105421_seed_governing_body_office_roles.rb').to_s
      BetterTogether::RoleResourcePermission.where(role_id: office_roles(platform)).delete_all
      office_roles(platform).delete_all

      2.times { ActiveRecord::Migration.suppress_messages { SeedGoverningBodyOfficeRoles.new.up } }

      expect(office_roles(platform).count).to eq(6)
      expect(office_roles(platform).find_by!(identifier: 'governing_body_director').name).to eq('Director')
    end
  end
end
