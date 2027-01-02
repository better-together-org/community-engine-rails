# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Seeds::Planner, '#call ordering' do
  let(:entry) { Struct.new(:id, :type, :position, :index, :note) }
  let(:planner) { described_class.allocate }

  def order(entries, deps)
    planner.send(:emit, entries, entries.to_h { |e| [e.id, deps.fetch(e.id, [])] }).map(&:note)
  end

  it 'holds a record until what it references has been emitted' do
    entries = [entry.new('page:a', :page, nil, 0, 'a'), entry.new('page:b', :page, nil, 1, 'b')]

    expect(order(entries, 'page:a' => ['page:b'])).to eq(%w[b a])
  end

  it 'emits both entries when two files carry the same id' do
    entries = [entry.new('page:a', :page, nil, 0, 'first'), entry.new('page:a', :page, nil, 1, 'second'),
               entry.new('page:b', :page, nil, 2, 'other')]

    expect(order(entries, 'page:a' => ['page:b'])).to eq(%w[other first second])
  end
end
