# frozen_string_literal: true

require 'rails_helper'

# A host application's additions are generated and checked by the same code as the engine's.
RSpec.describe 'API contract in a host application' do # rubocop:disable RSpec/DescribeClass
  let(:host) { Pathname(Dir.mktmpdir('api-host', Rails.root.join('tmp').to_s)) }
  let(:host_routes) do
    ActionDispatch::Routing::RouteSet.new.tap do |set|
      set.draw { post 'api/v1/meeting_notes', to: 'example/api/v1/meeting_notes#create' }
    end
  end
  let(:inventory) { BetterTogether::ApiContract::Inventory.new([BetterTogether::Engine.routes, host_routes]) }
  let(:config) { BetterTogether::ApiContract::Config.new }
  let(:check) { BetterTogether::ApiContract::Check.new(config, inventory) }

  before do
    host.join('config/api_contract/paths').mkpath
    allow(BetterTogether::ApiContract).to receive(:host_root).and_return(host)
  end

  after { FileUtils.rm_rf(host) }

  def write(name, data)
    file = host.join('config/api_contract', name)
    file.dirname.mkpath
    file.write(data.to_yaml)
  end

  def describe_meeting_notes
    write('paths/meeting_notes.yml',
          '/api/v1/meeting_notes' => { 'post' => { 'summary' => 'Add notes',
                                                   'responses' => { '201' => { 'description' => 'Added' } } } })
  end

  it 'HOST-1 names a host route that is not documented' do
    expect(check.problems).to eq(['post /api/v1/meeting_notes: routed but not documented'])
  end

  it 'HOST-1 accepts it once described, keeping the engine document' do
    describe_meeting_notes
    document = BetterTogether::ApiContract::Document.new(config, inventory)

    expect(check.problems).to eq([])
    expect(document.to_h['paths'].keys).to include('/api/v1/meeting_notes', '/api/v1/roles')
  end

  it 'HOST-1 merges host settings into an engine resource' do
    write('resources/posts.yml', 'types' => { 'meeting_date' => 'string' })

    expect(config.resources['posts']).to include('tag' => be_present, 'types' => include('meeting_date' => 'string'))
  end

  it 'HOST-1 adds to engine lists and accepts an empty exclusion file', :aggregate_failures do
    engine = BetterTogether::ApiContract::Config.new([BetterTogether::ApiContract.root.join('config/api_contract')])
    write('resources/posts.yml', 'write_only' => ['host_secret'])
    write('excluded.yml', 'operations' => nil)

    expect(config.resources.dig('posts', 'write_only'))
      .to match_array(Array(engine.resources.dig('posts', 'write_only')) | ['host_secret'])
    expect(config.excluded).to eq(engine.excluded)
  end

  it 'HOST-1 writes the document in the host and serves it', :aggregate_failures do
    describe_meeting_notes
    BetterTogether::ApiContract::Document.new(config, inventory).write

    expect(host.join('swagger/v1/swagger.yaml')).to exist
    expect(BetterTogether::ApiContract.document_path).to eq(host.join('swagger/v1/swagger.yaml'))
  end
end
