# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::ApplicationConnection do
  let(:manager) { create(:user, :confirmed, :platform_manager) }
  let(:host) { BetterTogether::Platform.find_by(host: true) }

  before { host.update!(require_manager_second_factor: true) }
  after { host.reload.update!(require_manager_second_factor: false) }

  def open_connection(methods)
    connect '/cable', env: { 'warden' => instance_double(Warden::Proxy, user: manager) },
                      session: { BetterTogether::Oidc::METHODS => methods }
  end

  it 'refuses a manager who still owes a second factor' do
    expect { open_connection(%w[pwd]) }.to have_rejected_connection
  end

  it 'accepts a trusted provider’s second step' do
    open_connection(%w[mfa])

    expect(connection.current_person).to eq(manager.person)
  end
end
