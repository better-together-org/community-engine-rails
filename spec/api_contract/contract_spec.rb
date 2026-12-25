# frozen_string_literal: true

require 'rails_helper'
require 'better_together/api_contract'

RSpec.describe 'API contract' do # rubocop:disable RSpec/DescribeClass
  let(:described_module) { BetterTogether::ApiContract }
  let(:document) { described_module::Document.new }

  it 'KEEP-1 has a committed document that matches the code' do
    expect(document.stale?).to be(false), 'run rake better_together:api:docs and commit the result'
  end

  it 'KEEP-1 describes, lists as a gap or excludes every routed operation' do
    expect(described_module::Check.new.problems).to eq([])
  end

  it 'KEEP-1 names an endpoint that is routed but not in the contract' do
    inventory = described_module::Inventory.new
    added = described_module::Inventory::Operation.new(verb: 'get', path: '/api/v1/unheard_of', controller: 'x', action: 'index')
    allow(inventory).to receive(:operations).and_return(inventory.operations + [added])

    problems = described_module::Check.new(described_module::Config.new, inventory).problems

    expect(problems).to eq(['get /api/v1/unheard_of: routed but not documented'])
  end

  it 'DOC-4 describes both ways to authenticate and requires one unless an operation is public' do
    expect(document.to_h.dig('components', 'securitySchemes').keys).to contain_exactly('bearer_auth', 'oauth2')
    expect(document.to_h.dig('paths', '/api/v1/roles', 'get', 'security').flat_map(&:keys))
      .to contain_exactly('bearer_auth', 'oauth2')
    expect(document.to_h.dig('paths', '/api/auth/sign-in', 'post', 'security')).to eq([])
  end

  it 'KEEP-3 rejects response fields the resource does not declare' do
    schemas = document.to_h.dig('components', 'schemas').select { |name, _| name.end_with?('Attributes') }

    expect(schemas.values.map { |schema| schema['additionalProperties'] }).to all(be(false))
  end

  it 'KEEP-3 requires a declaration for an attribute anonymous viewers cannot see' do
    schema = described_module::ResourceSchema.new('people', { 'tag' => 'People' })

    expect { schema.readable_attributes }.to raise_error(described_module::Error, /write_only or restricted/)
  end

  describe 'breaking changes' do
    let(:old) do
      { 'paths' => { '/a' => { 'get' => {} } },
        'components' => { 'schemas' => { 'Thing' => { 'properties' => { 'name' => {} } } } } }
    end

    it 'KEEP-2 reports removed operations, removed fields and new requirements' do
      new = { 'paths' => {},
              'components' => { 'schemas' => { 'Thing' => { 'properties' => { 'title' => {} }, 'required' => ['title'] } } } }

      expect(described_module::BreakingChanges.new(old, new).list).to contain_exactly(
        'get /a: operation removed', 'Thing: name removed', 'Thing: title is now required'
      )
    end

    it 'KEEP-2 accepts additions' do
      new = old.deep_merge('paths' => { '/b' => { 'get' => {} } })

      expect(described_module::BreakingChanges.new(old, new).list).to eq([])
    end
  end
end
