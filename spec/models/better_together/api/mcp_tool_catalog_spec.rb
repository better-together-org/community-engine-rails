# frozen_string_literal: true

require 'rails_helper'

# A new tool, or a new argument, cannot reach the public reference undescribed.
RSpec.describe BetterTogether::Api::McpToolCatalog do
  let(:tools) { described_class.new.tools }

  it 'DOC-5 lists every tool the MCP server registers' do
    expect(tools.map(&:name)).to match_array(BetterTogether.mcp_server.tools.keys.map(&:to_s))
  end

  it 'DOC-5 shows the tier the server applies to untagged and multiply tagged tools' do
    catalog = described_class.new

    expect([[], %i[authenticated admin], %i[public]].map { |tags| catalog.send(:tier, tags) })
      .to eq(%w[authenticated admin public])
  end

  it 'KEEP-1 requires a description and an access tier on every tool' do
    lacking = tools.reject { |tool| tool.description.present? && described_class::TIERS.include?(tool.tier) }

    expect(lacking.map(&:name)).to eq([])
  end

  it 'KEEP-1 requires a type and a description on every argument' do
    lacking = tools.flat_map do |tool|
      tool.arguments.reject { |a| a.type.present? && a.description.present? }.map { |a| "#{tool.name}##{a.name}" }
    end

    expect(lacking).to eq([])
  end
end
