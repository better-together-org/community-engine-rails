# frozen_string_literal: true

require 'rails_helper'

# The operator's seed import journey in the new platform wizard (acceptance criteria IMP-1 to IMP-7).
RSpec.describe 'Importing a seed packet in the new platform wizard', :accessibility, :js, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers
  include NewPlatformSetupDriving
  include ContentSecurityScanningHelpers

  let(:locale) { I18n.default_locale }
  let(:work_dir) { Dir.mktmpdir('seed-import-feature') }
  let(:archive) do
    File.join(work_dir, 'packet.tar.gz').tap do |path|
      build_packet(File.join(work_dir, 'src'), id: "feature-#{SecureRandom.hex(4)}", records: nav_records)
      entries = Dir.glob('**/*', base: File.join(work_dir, 'src')).select { |f| File.file?(File.join(work_dir, 'src', f)) }
                   .map { |f| [f, File.binread(File.join(work_dir, 'src', f))] }
      tar_gz(path, entries)
    end
  end

  before do
    configure_host_platform
    find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager)
    capybara_login_as_platform_manager
  end

  after { FileUtils.remove_entry(work_dir) }

  def upload_packet
    draft = drive_to_seed_import
    attach_file 'seed_import_packet', archive
    find('#new-platform-setup-seed-import-submit-btn').click
    expect(page).to have_css('#seed-import-progress', wait: 10)
    wait_for_subscription
    BetterTogether::SeedImport.current_for(draft)
  end

  def wait_for_subscription
    expect(page).to have_css('turbo-cable-stream-source[connected]', visible: :all, wait: 10)
  end

  it 'IMP-1 uploads in parts from the page when storage is S3', :aggregate_failures do
    client = stub_s3_storage
    client.stub_responses(:list_parts, parts: [], is_truncated: false)
    draft = drive_to_seed_import
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)

    attach_file 'seed_import_packet', archive
    find('#new-platform-setup-seed-import-submit-btn').click

    # The stubbed store takes no parts, so this stops after the upload has been opened and shown.
    expect(page).to have_css('#seed-upload-progress:not([hidden])', wait: 10)
    expect(page).to have_css('#seed-upload-progress[aria-valuenow="0"]', wait: 10)
    expect(page).to have_css('#seed-upload-through-server-btn', wait: 30)
    expect(BetterTogether::SeedImport.current_for(draft)).to be_uploading

    find('#seed-upload-through-server-btn').click
    expect(page).to have_css('#seed-import-progress', wait: 10)
  end

  it 'IMP-2 checks in the background, previews, and imports after confirmation', :aggregate_failures do
    import = upload_packet
    BetterTogether::Seeds::PreviewJob.perform_now(import.id)

    expect(page).to have_css('#seed-import-plan-created', wait: 10)
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)

    find('#new-platform-setup-seed-import-confirm-btn').click
    expect(page).to have_css('#seed-import-progress', wait: 10)
    wait_for_subscription
    BetterTogether::Seeds::PlantJob.perform_now(import.id)

    expect(page).to have_css('#seed-import-result.alert-success', wait: 10)
    expect(BetterTogether::NavigationItem.where(platform: import.platform, identifier: 'nav-home')).to exist
  end

  it 'IMP-3 shows the phase and counts live, and the same state after a reload', :aggregate_failures do
    import = upload_packet
    import.update!(status: 'planting')
    planting = I18n.t('better_together.wizard_step_definitions.new_platform_setup.seed_import.status.planting')
    expect(page).to have_css('#seed-import-progress', text: planting, wait: 10)

    wait_for_subscription
    BetterTogether::Seeds::ImportProgress.new(import).call(3, 7)
    expect(page).to have_css('#seed-import-progress-count', text: '3 / 7', wait: 10)

    import.with_run_lock do
      page.refresh
      expect(page).to have_css('#seed-import-progress', wait: 10)
    end
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  it 'IMP-3 reloads itself when a signal was missed, and only then', :aggregate_failures do
    import = upload_packet
    page.execute_script("document.querySelector('turbo-cable-stream-source').remove()")
    page.execute_script("document.getElementById('seed-import-progress')" \
                        ".setAttribute('data-better_together--auto-refresh-interval-value', '500')")
    page.execute_script("const el = document.getElementById('seed-import-progress'); el.replaceWith(el.cloneNode(true))")
    page.execute_script('window.btMarker = true')
    sleep 1.5
    expect(page.evaluate_script('window.btMarker')).to be(true)
    expect(page).to have_css('#seed-import-progress')

    import.update_columns(status: 'previewed', report: { 'errors' => [] })

    expect(page).to have_css('#seed-import-plan', wait: 10)
  end

  it 'IMP-4 states why a check failed and lets the operator retry', :aggregate_failures do
    import = upload_packet
    BetterTogether::Seeds::PacketStore.delete(import)
    BetterTogether::Seeds::PreviewJob.perform_now(import.id)

    expect(page).to have_css('#seed-import-failure-reason', wait: 10)
    expect(page).to have_css('#new-platform-setup-seed-import-retry-btn')
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  it 'keeps contrast on a failed import in dark mode' do
    import = upload_packet
    import.update!(status: 'failed', failure_reason: 'ActiveStorage::FileNotFoundError')
    visit better_together.new_platform_setup_step_seed_import_path(platform_id: import.platform.to_param, locale:)
    expect(page).to have_css('#seed-import-failure-reason', wait: 10)
    page.execute_script("document.documentElement.setAttribute('data-bs-theme', 'dark')")

    expect(page).to be_axe_clean.within('main').checking_only(:'color-contrast')
  end

  it 'IMP-5 offers a retry when an interrupted import stops reporting' do
    import = upload_packet
    import.update_columns(status: 'planting', updated_at: 2.hours.ago)
    visit better_together.new_platform_setup_step_seed_import_path(platform_id: import.platform.to_param, locale:)

    expect(page).to have_css('#new-platform-setup-seed-import-retry-btn', wait: 10)
  end

  it "IMP-6 states the host's storage is the default, and uses a platform's own only once it passes its test",
     :aggregate_failures do
    connection = instance_double(BetterTogether::Storage::ConnectionTest)
    allow(BetterTogether::Storage::ConnectionTest).to receive(:new).and_return(connection)
    allow(connection).to receive(:call)
      .and_return(BetterTogether::Storage::ConnectionTest::Result.new(false, 'AccessDenied'))
    draft = drive_to_storage
    expect(page).to have_css('#new-platform-setup-storage-default-btn')
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)

    fill_in_bucket
    find('#new-platform-setup-storage-submit-btn').click

    expect(page).to have_css('#new-platform-setup-storage-failure', text: 'AccessDenied', wait: 10)
    expect(draft.reload.active_storage_configuration).to be_nil
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)

    find('#new-platform-setup-storage-default-btn').click
    expect(page).to have_css('#seed_import_packet', wait: 10)
    expect(draft.reload.active_storage_configuration).to be_nil
  end

  it 'IMP-7 counts and lists the imported files still waiting for a scan', :aggregate_failures do
    allow(BetterTogether::ContentSecurity::Configuration).to receive(:enabled?).and_return(true)
    draft = drive_to_seed_import
    create(:better_together_seed_import, platform: draft, status: 'completed', report: { created: 2 })
    scanned_file(draft, 'annual-report.pdf', 'pending_scan')
    scanned_file(draft, 'poster.pdf', 'review_required')

    visit better_together.new_platform_setup_step_seed_import_path(platform_id: draft.to_param, locale:)

    expect(page).to have_css('#seed-import-files-waiting-count', text: '2', wait: 10)
    expect(page).to have_css('#seed-import-files-list li', count: 2)
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  def fill_in_bucket
    find("[name='storage_configuration[service_type]'] option[value='s3_compatible']").select_option
    { endpoint: 'https://s3.example.com', bucket: 'tenant-files', region: 'garage',
      access_key_id: 'AKIDEXAMPLE', secret_access_key: 'not-a-real-secret' }.each do |field, value|
      find("[name='storage_configuration[#{field}]']").set(value)
    end
  end
end
