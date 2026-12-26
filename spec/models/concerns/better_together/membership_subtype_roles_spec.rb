# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Membership, 'with community subtype roles' do # rubocop:disable RSpec/DescribeMethod,RSpec/SpecFilePathFormat
  let!(:guild) { subtype('MembershipRoleProbe::GuildCommunity') }
  let!(:lodge) { subtype('MembershipRoleProbe::LodgeCommunity') }
  let(:member) { create(:better_together_person) }
  let(:guild_community) { create(:better_together_community).becomes!(guild).tap(&:save!) }
  let(:guild_role) { create(:better_together_role, resource_type: guild.name) }

  def subtype(name)
    stub_const('MembershipRoleProbe', Module.new) unless defined?(MembershipRoleProbe)
    stub_const(name, Class.new(BetterTogether::Community)).tap do |klass|
      klass.include(BetterTogether::CommunitySubtype)
    end
  end

  after do
    registered = BetterTogether::Resourceful.instance_variable_get(:@registered)
    registered.delete_if { |name, _| name.start_with?('MembershipRoleProbe::') }
  end

  def membership(joinable, role)
    BetterTogether::PersonCommunityMembership.new(joinable:, member:, role:, status: 'active')
  end

  it "holds its subtype's role and reads it back", :aggregate_failures do
    record = membership(guild_community, guild_role)

    expect(record.save).to be(true)
    expect(BetterTogether::PersonCommunityMembership.find(record.id).role).to eq(guild_role)
  end

  it "grants the subtype role's permissions on that community" do
    permission = create(:better_together_resource_permission, resource_type: 'BetterTogether::Community')
    guild_role.assign_resource_permissions([permission.identifier])
    membership(guild_community, guild_role).save!

    expect(member.permitted_to?(permission.identifier, guild_community)).to be(true)
  end

  it 'still holds an ordinary community role' do
    expect(membership(guild_community, create(:better_together_role, :community_role))).to be_valid
  end

  it 'refuses a subtype role on an ordinary community or another subtype', :aggregate_failures do
    others = [create(:better_together_community), create(:better_together_community).becomes!(lodge).tap(&:save!)]

    others.each do |community|
      record = membership(community, guild_role)

      expect(record).not_to be_valid
      expect(record.errors[:role]).to be_present
    end
  end

  it 'still finds no platform role by id' do
    role = create(:better_together_role, :platform_role)
    record = BetterTogether::PersonCommunityMembership.new(joinable: guild_community, member:, role_id: role.id)

    expect(record).not_to be_valid
  end
end
