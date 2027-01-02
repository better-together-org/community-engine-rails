# frozen_string_literal: true

require 'rails_helper'

# MF-1, MF-2, MF-5: enrolling a code app, one-time backup codes, no phone number.
RSpec.describe BetterTogether::SecondFactorAccount do
  subject(:user) { create(:better_together_user) }

  let(:secret) { user.start_second_factor_enrolment! }

  def current_code
    ROTP::TOTP.new(secret).at(Time.current)
  end

  def enrol
    user.confirm_second_factor!(current_code).tap { travel 1.minute }
  end

  it 'asks for nothing until a code from the app is confirmed', :aggregate_failures do
    expect(secret).to be_present
    expect(user.second_factor?).to be(false)
    expect(user.confirm_second_factor!('000000x')).to be_nil
    expect(user.reload.second_factor?).to be(false)
  end

  it 'keeps a confirmed secret when an older copy of the account starts again', :aggregate_failures do
    secret
    older = user.class.find(user.id)
    enrol

    expect(older.start_second_factor_enrolment!).to be(false)
    expect(user.reload.otp_secret).to eq(secret)
  end

  it 'gives ten backup codes once, and stores only their digests', :aggregate_failures do
    codes = enrol

    expect(codes.size).to eq(10)
    expect(user.reload.otp_backup_codes).not_to include(*codes)
  end

  it 'stores the secret encrypted' do
    secret
    stored = user.class.connection.select_value(
      "SELECT otp_secret FROM better_together_users WHERE id = '#{user.id}'"
    )

    expect(stored).not_to include(secret)
  end

  it 'takes a code from the app once', :aggregate_failures do
    enrol
    code = current_code

    expect(user.verify_second_factor!(code)).to eq(:totp)
    expect(user.verify_second_factor!(code)).to be_nil
  end

  it 'takes each backup code once, however it is typed', :aggregate_failures do
    code = enrol.first

    expect(user.verify_second_factor!(code.upcase.scan(/.{4}/).join('-'))).to eq(:backup_code)
    expect(user.verify_second_factor!(code)).to be_nil
  end

  it 'refuses the old backup codes after new ones are made', :aggregate_failures do
    old = enrol.first
    fresh = user.replace_backup_codes!

    expect(user.verify_second_factor!(old)).to be_nil
    expect(user.verify_second_factor!(fresh.first)).to eq(:backup_code)
  end

  it 'forgets everything when the factor is removed', :aggregate_failures do
    code = enrol.first
    user.remove_second_factor!

    expect(user.reload.second_factor?).to be(false)
    expect(user.otp_secret).to be_nil
    expect(user.verify_second_factor!(code)).to be_nil
  end

  it 'never serializes the factor' do
    enrol

    expect(user.as_json.keys & described_class::SECRET_ATTRIBUTES).to be_empty
  end

  it 'cannot be started without encryption keys' do
    allow(described_class).to receive(:available?).and_return(false)

    expect(user.start_second_factor_enrolment!).to be(false)
  end
end
