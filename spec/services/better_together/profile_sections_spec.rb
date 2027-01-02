# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::ProfileSections do
  def keys(owner = :community)
    described_class.for(owner).map(&:key)
  end

  around do |example|
    before = %i[community person].to_h { |owner| [owner, described_class.for(owner).dup] }
    example.run
  ensure
    before.each { |owner, sections| described_class.for(owner).replace(sections) }
  end

  it 'lists the community sections in page order' do
    expect(keys).to eq(%w[about contact members board roles-and-permissions usage pages posts events])
  end

  it 'lists the person sections in page order' do
    expect(keys(:person)).to eq(%w[about contact calendar host-app pages contributions service platforms
                                   communities permissions agreements])
  end

  it 'places a host section after the one named' do
    described_class.register(:community, :venue, pane: 'venues/tab', after: :about)

    expect(keys.first(3)).to eq(%w[about venue contact])
  end

  it 'replaces a section registered again, so reloading adds no duplicates' do
    2.times { described_class.register(:community, :venue, pane: 'venues/tab') }

    expect(keys.count('venue')).to eq(1)
  end
end
