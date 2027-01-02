# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'New platform setup seed import in other locales and failure text', :as_platform_manager do
  let(:locale) { I18n.default_locale }
  let(:draft) do
    get better_together.new_platform_setup_path(locale:)
    BetterTogether::Platform.order(created_at: :desc).first
  end

  def post_step(step, fields)
    post better_together.public_send("new_platform_setup_step_#{step}_path", platform_id: draft.to_param, locale:), params: fields
    draft.reload # the wizard addresses the platform by its chosen name once it has one
  end

  # The seed import page is only served once the earlier steps are done.
  before do
    suffix = SecureRandom.hex(6)
    post_step(:update_welcome, { locale: locale.to_s })
    post_step(:create_platform_identity,
              { platform: { name: "Tenant #{suffix}", description: 'A place.', host_url: "https://tenant-#{suffix}.example.com",
                            time_zone: 'UTC', privacy: 'private' } })
    post_step(:create_domain, { skip_step: '1' })
    post_step(:create_steward_account,
              { user: { email: "steward-#{suffix}@example.com", password: '!StrongPass12345?',
                        password_confirmation: '!StrongPass12345?',
                        person_attributes: { identifier: "steward-#{suffix}", name: 'Steward', description: 'Steward.' } } })
    post_step(:create_invite_members, { skip_step: '1' })
    post_step(:create_storage, { skip_step: '1' })
  end

  def show(page_locale = locale)
    get better_together.new_platform_setup_step_seed_import_path(platform_id: draft.to_param, locale: page_locale)
    Nokogiri::HTML(response.body)
  end

  def failed_import(reason)
    create(:better_together_seed_import, platform: draft, status: 'failed', failure_reason: reason)
  end

  %i[es fr uk].each do |other|
    it "finds the platform by its slug in #{other}", :aggregate_failures do
      expect(draft.to_param).not_to eq(draft.id)

      show(other)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t('better_together.wizard_step_definitions.new_platform_setup.seed_import.hero.title',
                                              locale: other))
    end
  end

  it 'still refuses an unknown slug' do
    get better_together.new_platform_setup_step_seed_import_path(platform_id: 'no-such-platform', locale: :es)

    expect(response).to have_http_status(:not_found)
  end

  def reason_text(page_locale)
    show(page_locale).at_css('#seed-import-failure-reason')
  end

  def translated(key, page_locale)
    I18n.t("better_together.wizard_step_definitions.new_platform_setup.seed_import.failure.#{key}", locale: page_locale)
  end

  it 'says in words that the packet file is missing, without the class name', :aggregate_failures do
    failed_import('ActiveStorage::FileNotFoundError')

    expect(reason_text(:fr).text.strip).to eq(translated(:archive_missing, :fr))
    expect(response.body).not_to include('FileNotFoundError')
  end

  it 'hides any other class name behind a translated message' do
    failed_import('ActiveRecord::StatementInvalid')

    expect(reason_text(:es).text.strip).to eq(translated(:unexpected, :es))
  end

  it 'translates the fixed packet checks' do
    failed_import(BetterTogether::Seeds::PacketStore::OVERSIZE)

    expect(reason_text(:uk).text.strip).to eq(translated(:packet_oversize, :uk))
  end

  it 'keeps the detail of a rejected packet under a translated lead, marked as English and able to wrap', :aggregate_failures do
    detail = "notes.txt: not part of the packet layout #{'long' * 150}"
    failed_import(detail)

    reason = reason_text(:es)
    expect(reason.text).to include(translated(:rejected, :es))
    expect(reason.at_css('[lang="en"]').text).to eq(detail)
    expect(reason['class']).to include('text-break')
  end
end
