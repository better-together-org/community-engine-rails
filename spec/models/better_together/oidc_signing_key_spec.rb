# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::OidcSigningKey do
  let(:platform) { create(:better_together_platform) }

  describe 'creation' do
    it 'generates a key, its thumbprint id and an activation time' do
      key = create(:better_together_oidc_signing_key, platform:)

      expect(key).to have_attributes(algorithm: 'RS256', status: 'active', kid: key.jwk.kid)
      expect(key.activated_at).to be_present
    end

    it 'keeps the private key encrypted at rest and out of serialisation and inspection' do
      key = create(:better_together_oidc_signing_key, platform:)
      stored = described_class.connection.select_value(
        described_class.where(id: key.id).select(:private_key).to_sql
      )

      expect(stored).not_to include('PRIVATE KEY')
      expect(key.as_json).not_to have_key('private_key')
      expect(key.inspect).not_to include('PRIVATE KEY')
    end

    it 'publishes only the public half' do
      jwk = create(:better_together_oidc_signing_key, platform:).public_jwk

      expect(jwk.keys.map(&:to_s)).to contain_exactly('kty', 'n', 'e', 'kid', 'use', 'alg')
    end
  end

  describe '.current_for!' do
    it 'creates one key per platform and reuses it' do
      first = described_class.current_for!(platform)

      expect(described_class.current_for!(platform)).to eq(first)
      expect(described_class.current_for!(create(:better_together_platform))).not_to eq(first)
    end
  end

  describe '.rotate!' do
    it 'supersedes the active key while keeping it published' do
      old = described_class.current_for!(platform)
      new_key = described_class.rotate!(platform)

      expect(old.reload).to be_retiring
      expect(described_class.current_for!(platform)).to eq(new_key)
      expect(described_class.for_platform(platform).published).to contain_exactly(old, new_key)
    end
  end

  describe '.rotate! on a platform whose stored settings lack a key' do
    it 'still rotates' do
      described_class.current_for!(platform)
      platform.update_columns(settings: platform.settings.except('allow_user_themes'))
      loaded = BetterTogether::Platform.find(platform.id)

      expect { described_class.rotate!(loaded) }.to change(described_class, :count).by(1)
    end
  end

  describe '.rotate! with revoke' do
    it 'withdraws every earlier key at once and erases its private half' do
      old = described_class.current_for!(platform)
      older = create(:better_together_oidc_signing_key, :retiring, platform:)

      new_key = described_class.rotate!(platform, revoke: true)

      expect([old, older].map { |key| key.reload.status }).to all(eq('retired'))
      expect([old, older].map(&:private_key)).to all(be_nil)
      expect(described_class.for_platform(platform).published).to contain_exactly(new_key)
    end
  end

  describe 'a key that can no longer be decrypted' do
    it 'is still published and can still be replaced' do
      old = described_class.current_for!(platform)
      described_class.where(id: old.id).update_all("private_key = 'not-a-ciphertext'")

      expect(described_class.find(old.id).public_jwk[:kid]).to eq(old.kid)
      expect { described_class.rotate!(platform, revoke: true) }.not_to raise_error
    end
  end

  describe 'retirement' do
    it 'erases the private key of a key superseded long enough ago' do
      old = create(:better_together_oidc_signing_key, :retiring, platform:, superseded_at: 8.days.ago)
      recent = create(:better_together_oidc_signing_key, :retiring, platform:)

      described_class.due_for_retirement.find_each(&:retire!)

      expect(old.reload).to have_attributes(status: 'retired', private_key: nil)
      expect(recent.reload).to be_retiring
      expect(described_class.for_platform(platform).published).not_to include(old)
    end
  end
end
