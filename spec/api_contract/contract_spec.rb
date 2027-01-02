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
    expect(document.to_h.dig('components', 'securitySchemes').keys).to contain_exactly('bearer_auth', 'oauth2', 'inbound_email_password')
    expect(document.to_h.dig('paths', '/api/v1/posts', 'get', 'security').flat_map(&:keys))
      .to contain_exactly('bearer_auth', 'oauth2')
    expect(document.to_h.dig('paths', '/api/auth/sign-in', 'post', 'security')).to eq([])
    expect(document.to_h.dig('paths', '/api/v1/membership_requests', 'post', 'security')).to include({})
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
    # A document with one operation whose response schema is shared.
    let(:api_doc) do
      lambda do |body, response: { 'name' => { 'type' => 'string' } }, **operation|
        answer = { 'content' => { 'application/json' => { 'schema' => { '$ref' => '#/components/schemas/T' } } } }
        request = { 'content' => { 'application/json' => { 'schema' => body } } }
        post = { 'requestBody' => request, 'responses' => { '200' => answer } }.merge(operation.stringify_keys)
        { 'paths' => { '/a' => { 'post' => post } }, 'components' => { 'schemas' => { 'T' => { 'properties' => response } } } }
      end
    end

    let(:old) { api_doc.call({ 'properties' => { 'email' => { 'type' => 'string' } } }, parameters: [{ 'name' => 'q' }]) }

    let(:changes) { ->(new) { described_module::BreakingChanges.new(old, new).list } }

    it 'KEEP-2 reports removed operations' do
      expect(changes.call({ 'paths' => {} })).to eq(['post /a: operation removed'])
    end

    it 'KEEP-2 reports a new required request field, a lost parameter and a changed response type' do
      body = { 'properties' => { 'email' => { 'type' => 'string' } }, 'required' => ['email'] }
      new = api_doc.call(body, response: { 'name' => { 'type' => 'integer' } })

      expect(changes.call(new)).to contain_exactly('post /a: parameter q removed', 'post /a: request field email is now required',
                                                   'post /a: response field name changed type')
    end

    it 'KEEP-2 reports removed response fields and new authentication' do
      new = api_doc.call({ 'properties' => { 'email' => { 'type' => 'string' } } }, response: {},
                                                                                    parameters: [{ 'name' => 'q' }],
                                                                                    security: [{ 'bearer_auth' => [] }])

      expect(changes.call(new)).to contain_exactly('post /a: response field name removed', 'post /a: authentication is now required')
    end

    it 'KEEP-2 reports a public operation that starts requiring sign-in' do
      public_doc = api_doc.call({}, security: [{}, { 'bearer_auth' => [] }])
      signed_in = api_doc.call({}, security: [{ 'bearer_auth' => [] }])

      expect(described_module::BreakingChanges.new(public_doc, signed_in).list)
        .to eq(['post /a: authentication is now required'])
    end

    it 'KEEP-2 compares the record inside a record-or-null response' do
      wrapped = lambda do |properties|
        data = { 'anyOf' => [{ 'properties' => properties }, { 'type' => 'null' }] }
        api_doc.call({}, response: { 'data' => data })
      end

      expect(described_module::BreakingChanges.new(wrapped.call({ 'name' => {} }), wrapped.call({})).list)
        .to eq(['post /a: response field data.name removed'])
    end

    it 'KEEP-2 accepts additions' do
      new = old.deep_merge('paths' => { '/b' => { 'get' => {} } },
                           'components' => { 'schemas' => { 'T' => { 'properties' => { 'extra' => {} } } } })

      expect(changes.call(new)).to eq([])
    end
  end
end
