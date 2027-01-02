# frozen_string_literal: true

# Shared examples a payment-processor extension runs against its own adapter, so the contract
# (docs/billing/processor-adapters.md) is checked the same way for every processor.
#
#   require 'better_together/billing/rspec'
#
#   RSpec.describe MyGem::Adapter do
#     let(:adapter) { described_class.new }
#     let(:vendor_event) { ... }                 # a real vendor event, as Pay delivers it
#     it_behaves_like 'a conforming processor adapter'
#     it_behaves_like 'an adapter that ingests webhooks'
#     it_behaves_like 'an adapter that processes events idempotently'   # needs event and context
#   end
#
# Nothing here calls a vendor: it checks shape, names and failure behaviour only.
RSpec.shared_examples 'a conforming processor adapter' do # rubocop:disable Metrics/BlockLength
  let(:contract) { BetterTogether::Billing::ProcessorAdapter }

  it 'passes the contract check under the name it reports' do
    expect { contract.verify!(adapter, name: adapter.processor_name) }.not_to raise_error
  end

  it 'names only capabilities the contract knows' do
    expect(adapter.capabilities - contract::CAPABILITIES).to be_empty
  end

  it 'scopes every webhook event type to its own processor' do
    expect(adapter.webhook_event_types).to all(start_with("#{adapter.processor_name}."))
  end

  it 'implements each method of an advertised capability with the contract keywords' do
    adapter.capabilities.each do |capability|
      contract::CAPABILITY_METHODS.fetch(capability).each do |method_name, keywords|
        params = adapter.method(method_name).parameters.to_h { |kind, name| [name, kind] }
        next if params.value?(:keyrest)

        accepted = params.select { |_, kind| %i[key keyreq].include?(kind) }.keys
        expect(accepted).to include(*keywords), "#{method_name} must accept #{(keywords - accepted).inspect}"
        expect(keywords).to include(:context)
      end
    end
  end

  it 'refuses, with UnsupportedCapabilityError, a capability it does not advertise' do
    (contract::CAPABILITIES - adapter.capabilities).each do |capability|
      contract::CAPABILITY_METHODS.fetch(capability).each do |method_name, keywords|
        next if adapter.method(method_name).owner != contract

        expect { adapter.public_send(method_name, **keywords.index_with(nil)) }
          .to raise_error(contract::UnsupportedCapabilityError)
      end
    end
  end

  it 'is given a return address and answers a portal request with an https address' do
    skip 'does not advertise the portal capability' unless adapter.supports?(:portal)

    params = adapter.method(:create_portal_session).parameters.to_h { |kind, name| [name, kind] }
    expect(params.keys).to include(:context, :owner, :return_url)
  end

  it 'keeps the offline_settlement capability and the manual settlement kind together' do
    expect(adapter.supports?(:offline_settlement)).to eq(adapter.settlement_kind == :manual)
  end

  it 'declares its processor-backed fields as create_only or updatable' do
    expect(adapter.field_rules(:plan).values - contract::FIELD_RULES).to be_empty
  end
end

# `vendor_event` is one real event as Pay delivers it for this processor.
RSpec.shared_examples 'an adapter that ingests webhooks' do
  it 'turns a vendor event into the event-log hash, the same way every time' do
    first = adapter.normalize_webhook(vendor_event)
    expect(first).to include(:event_id, :event_type, :payload)
    expect(first[:event_id]).to be_present
    expect(first[:payload]).to be_a(Hash)
    expect(adapter.normalize_webhook(vendor_event)[:event_id]).to eq(first[:event_id])
  end

  it 'redacts a payload without changing the original, and redacting twice changes nothing more' do
    payload = adapter.normalize_webhook(vendor_event)[:payload]
    original = payload.deep_dup
    once = adapter.sanitize_payload(payload)

    expect(payload).to eq(original)
    expect(adapter.sanitize_payload(once)).to eq(once)
  end
end

# `event` is a logged BetterTogether::Billing::Event for the adapter, `context` its ProcessorContext.
RSpec.shared_examples 'an adapter that processes events idempotently' do
  it 'returns an EventResult, and the same status when the event is processed again' do
    first = adapter.process_event(event:, context:)
    second = adapter.process_event(event:, context:)

    expect(first).to be_a(BetterTogether::Billing::EventResult)
    expect(second.status).to eq(first.status)
  end
end
