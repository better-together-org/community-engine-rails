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

  it 'marks up the direct upload when the storage is S3', :aggregate_failures do
    stub_s3_storage
    create(:better_together_seed_import, platform: draft, status: 'uploading', filename: 'packet.tar.gz')

    get better_together.new_platform_setup_step_seed_import_path(platform_id: draft.to_param, locale:)

    body = parsed_response
    form = body.at_css('form#seed-import-upload-form[data-controller="better_together--seed-upload"]')
    expect(form).to be_present
    %w[start-url part-url complete-url].each { |name| expect(form["data-better_together--seed-upload-#{name}-value"]).to be_present }
    %w[file submit progress bar status error].each do |name|
      expect(form.at_css("[data-better_together--seed-upload-target='#{name}']")).to be_present
    end
    expect(form.at_css('#seed-upload-progress[role="progressbar"][hidden]')).to be_present
    expect(form.at_css('#seed-upload-status[role="status"]')).to be_present
    expect(form.at_css('#seed-upload-error[role="alert"][hidden]')).to be_present
    expect(body.at_css('#seed-import-unfinished').text).to include('packet.tar.gz')
    expect(body.at_css('meta[name="turbo-visit-control"][content="reload"]')).to be_present
    expect(response.headers['Content-Security-Policy']).to match(%r{connect-src[^;]*https://objects\.example\.test})
  end

  it 'shows a checked packet together with a later unfinished upload', :aggregate_failures do
    create(:better_together_seed_import, platform: draft, status: 'previewed', report: { errors: [] })
    create(:better_together_seed_import, platform: draft, status: 'uploading', filename: 'later.tar.gz')

    get better_together.new_platform_setup_step_seed_import_path(platform_id: draft.to_param, locale:)

    expect(parsed_response.at_css('#seed-import-plan')).to be_present
    expect(parsed_response.at_css('#seed-import-unfinished').text).to include('later.tar.gz')
  end

  it 'lists the files still waiting for a scan after an import, for this platform only', :aggregate_failures do
    create(:better_together_seed_import, platform: draft, status: 'completed')
    attach = lambda do |platform, name, state|
      blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(name), filename: name, content_type: 'text/plain')
      BetterTogether::ContentSecurity::Item.create!(
        platform:, blob:, attachable: platform, attachment_name: name, source_surface: 'attachments',
        lifecycle_state: state, aggregate_verdict: state
      )
    end
    attach.call(draft, 'waiting.pdf', 'pending_scan')
    attach.call(draft, 'held.pdf', 'review_required')
    attach.call(draft, 'clean.pdf', 'clean')
    attach.call(create(:better_together_platform), 'elsewhere.pdf', 'pending_scan')

    get better_together.new_platform_setup_step_seed_import_path(platform_id: draft.to_param, locale:)

    list = parsed_response.at_css('#seed-import-files #seed-import-files-list').text
    expect(list).to include('waiting.pdf', 'held.pdf')
    expect(list).not_to include('clean.pdf', 'elsewhere.pdf')
    expect(parsed_response.at_css('#seed-import-files-waiting-count').text).to include('2')
    expect(parsed_response.at_css('#seed-import-files-check-btn')).to be_present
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
