# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Seeds::Planner do
  let(:platform) { create(:better_together_platform) }
  let(:dir) { Dir.mktmpdir('seed-order') }

  after { FileUtils.remove_entry(dir) }

  def item(key, parent: nil, position: 0)
    refs = { 'navigation_area' => 'navigation_area:main-nav' }
    refs['parent'] = "navigation_item:#{parent}" if parent
    { 'key' => key, 'attributes' => { 'item_type' => 'link', 'url' => "/#{key}", 'visible' => true, 'privacy' => 'private' },
      'translations' => { 'en' => { 'title' => key } }, 'refs' => refs, 'position' => position }
  end

  def plan_for(items)
    build_packet(dir, records: { navigation_area: nav_records[:navigation_area], navigation_item: items })
    described_class.call(packet: BetterTogether::Seeds::Packet.load(dir), platform:)
  end

  it 'places a record after the ones it refers to, even when it sorts first' do
    plan = plan_for([item('child', parent: 'parent', position: 0), item('parent', position: 1)])
    order = plan.items.map { |planned| planned.entry.id }

    expect(plan.errors).to be_empty
    expect(order).to eq(%w[navigation_area:main-nav navigation_item:parent navigation_item:child])
  end

  it 'reports a reference cycle instead of looping' do
    plan = plan_for([item('one', parent: 'two'), item('two', parent: 'one')])

    expect(plan.errors.pluck(:message).join).to include('reference cycle')
  end
end
