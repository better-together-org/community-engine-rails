# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Authorship seed type' do # rubocop:disable RSpec/DescribeClass
  let(:source) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  let(:target) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  let(:packet_dir) { Dir.mktmpdir('seed-authorship') }
  let(:export_dir) { Dir.mktmpdir('seed-authorship-export') }

  after do
    FileUtils.remove_entry(packet_dir)
    FileUtils.remove_entry(export_dir)
  end

  def credit(role, position)
    { 'key' => "ann/issue/#{role}", 'attributes' => { 'role' => role, 'contribution_type' => 'content' },
      'refs' => { 'author' => 'person:ann-author', 'authorable' => 'page:issue-one' }, 'position' => position }
  end

  def plant(platform, path: packet_dir)
    BetterTogether::Seeds::Plant.call(path:, platform:, apply: true)
  end

  def credits_on(platform)
    BetterTogether::Authorship.where(platform_id: platform.id)
  end

  before do
    build_packet(packet_dir, records: {
                   page: [{ 'key' => 'issue-one', 'attributes' => { 'slug' => 'issue-one', 'privacy' => 'public' },
                            'translations' => { 'en' => { 'title' => 'Issue one' } } }],
                   person: [{ 'key' => 'ann-author', 'attributes' => { 'privacy' => 'public' },
                              'translations' => { 'en' => { 'name' => 'Ann Author' } } }],
                   authorship: [credit('author', 0), credit('editor', 1)]
                 })
  end

  it 'plants one credit per person, page and role, and reruns change nothing', :aggregate_failures do
    expect(plant(source)[:errors]).to be_blank
    expect(plant(source)[:errors]).to be_blank

    expect(credits_on(source).order(:position).pluck(:role)).to eq(%w[author editor])
    expect(credits_on(source).map { |a| a.author.identifier }.uniq).to eq(['ann-author'])
  end

  it 'notifies nobody' do
    expect(BetterTogether::PageAuthorshipNotifier).not_to receive(:with)

    plant(source)
  end

  it 'travels with an export to another platform', :aggregate_failures do
    plant(source)
    out = File.join(export_dir, 'out')
    BetterTogether::Seeds::PlatformExport.call(platform: source, destination: out)

    expect(plant(target, path: out)[:errors]).to be_blank
    expect(credits_on(target).pluck(:role)).to contain_exactly('author', 'editor')
  end

  it 'carries page numbers to another platform (AC-P11)' do
    plant(source)
    credits_on(source).find_by(role: 'editor').update!(pages: '12-15')
    out = File.join(export_dir, 'out')
    BetterTogether::Seeds::PlatformExport.call(platform: source, destination: out)
    plant(target, path: out)

    expect(credits_on(target).find_by(role: 'editor').pages).to eq('12-15')
  end

  it 'leaves credits out of an export without people' do
    plant(source)

    result = BetterTogether::Seeds::PlatformExport.call(platform: source, destination: File.join(export_dir, 'out'),
                                                        include_people: false)

    expect(result.counts).not_to include(:authorship)
  end
end
