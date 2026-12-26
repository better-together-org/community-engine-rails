# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the optional seed import step of the new-platform wizard. Docs screenshot specs and
# feature specs target these identifiers.
RSpec.describe 'New platform setup seed import step DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let(:draft) do
    get better_together.new_platform_setup_path(locale:)
    BetterTogether::Platform.order(created_at: :desc).first
  end

  before do
    suffix = SecureRandom.hex(6)
    post better_together.new_platform_setup_step_update_welcome_path(platform_id: draft.to_param, locale:), params: { locale: locale.to_s }
    post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
         params: { platform: { name: "Tenant #{suffix}", description: 'A place.', host_url: "https://tenant-#{suffix}.example.com",
                               time_zone: 'UTC', privacy: 'private' } }
    draft.reload # the wizard now addresses the platform by its chosen name
    post better_together.new_platform_setup_step_create_domain_path(platform_id: draft.to_param, locale:), params: { skip_step: '1' }
    post better_together.new_platform_setup_step_create_steward_account_path(platform_id: draft.to_param, locale:),
         params: { user: { email: "steward-#{suffix}@example.com", password: '!StrongPass12345?', password_confirmation: '!StrongPass12345?',
                           person_attributes: { identifier: "steward-#{suffix}", name: 'Steward', description: 'First steward.' } } }
    post better_together.new_platform_setup_step_create_invite_members_path(platform_id: draft.to_param, locale:), params: { skip_step: '1' }
    post better_together.new_platform_setup_step_create_storage_path(platform_id: draft.to_param, locale:), params: { skip_step: '1' }
  end

  it 'renders the upload form, file field, upload button and skip button' do # rubocop:disable RSpec/MultipleExpectations
    get better_together.new_platform_setup_step_seed_import_path(platform_id: draft.to_param, locale:)

    body = parsed_response
    expect(body.at_css('form#seed-import-upload-form[enctype="multipart/form-data"]')).to be_present
    expect(body.at_css('input#seed_import_packet[type="file"]')).to be_present
    expect(body.at_css('label[for="seed_import_packet"]')).to be_present
    expect(body.at_css('#new-platform-setup-seed-import-submit-btn')).to be_present
    expect(body.at_css('#new-platform-setup-seed-import-skip-btn')).to be_present
    expect(body.at_css('#new-platform-setup-progress li[aria-current="step"]').text).to include(
      I18n.t('better_together.wizard_step_definitions.new_platform_setup.seed_import.progress.step_name')
    )
  end

  # parsed_response is memoized per example, so parse each response as it arrives.
  def page_now
    Nokogiri::HTML(response.body)
  end

  it 'renders stable ids for the checking, preview and failed states', :aggregate_failures do
    import = create(:better_together_seed_import, platform: draft, status: 'previewing')
    get better_together.new_platform_setup_step_seed_import_path(platform_id: draft.to_param, locale:)
    expect(page_now.at_css('#seed-import-progress #seed-import-refresh-btn')).to be_present
    expect(page_now.at_css('#seed-import-progress #seed-import-progress-count')).to be_present
    expect(page_now.at_css('#seed-import-phase[role="status"]')).to be_present
    expect(page_now.at_css('meta[name="turbo-refresh-scroll"][content="preserve"]')).to be_present
    expect(page_now.at_css('turbo-cable-stream-source')).to be_present

    import.update!(status: 'previewed', report: { errors: [] })
    get better_together.new_platform_setup_step_seed_import_path(platform_id: draft.to_param, locale:)
    expect(page_now.at_css('#seed-import-plan #seed-import-plan-created')).to be_present
    expect(page_now.at_css('#new-platform-setup-seed-import-confirm-btn')).to be_present

    import.update!(status: 'failed', failure_reason: 'Unreadable.')
    get better_together.new_platform_setup_step_seed_import_path(platform_id: draft.to_param, locale:)
    expect(page_now.at_css('#seed-import-result #seed-import-failure-reason')).to be_present
    expect(page_now.at_css('#new-platform-setup-seed-import-retry-btn')).to be_present
  end
end
