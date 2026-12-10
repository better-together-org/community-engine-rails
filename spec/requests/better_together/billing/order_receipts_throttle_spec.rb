# frozen_string_literal: true

require 'rails_helper'

# Emailing a receipt again sends a message with a PDF each time, so it has its own per-IP limit.
RSpec.describe 'Billing order receipts throttle', :skip_host_setup do # rubocop:disable RSpec/DescribeClass
  let(:throttle) { Rack::Attack.throttles['billing/order_receipts/ip'] }

  def request_for(path, method: 'POST', ip: '203.0.113.9')
    Rack::Attack::Request.new(Rack::MockRequest.env_for(path, method:, 'REMOTE_ADDR' => ip))
  end

  it 'is registered at 10 requests a minute' do
    expect([throttle.limit, throttle.period]).to eq([10, 60])
  end

  it 'counts resend requests by IP and ignores other pages and GET', :aggregate_failures do
    expect(throttle.block.call(request_for('/en/billing/orders/abc/receipt'))).to eq('203.0.113.9')
    expect(throttle.block.call(request_for('/en/billing/orders/abc/receipt', method: 'GET'))).to be_nil
    expect(throttle.block.call(request_for('/en/billing/orders/abc'))).to be_nil
  end
end
