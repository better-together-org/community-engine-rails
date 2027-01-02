# frozen_string_literal: true

# Capture command (run from repo root):
#   RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec \
#     spec/docs_screenshots/better_together/new_platform_setup_wizard_spec.rb
#
# Documents the new_platform_setup wizard (community-engine-rails#1682) —
# provisions additional tenant platforms end-to-end, distinct from the
# singleton host_setup wizard. Each `it` block independently drives the
# wizard from a fresh login up to the step being captured, since
# CapybaraScreenshotEngine.capture resets Capybara sessions (and therefore
# auth cookies) before every capture.

require 'rails_helper'

RSpec.describe 'Documentation screenshots for the new_platform_setup wizard', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers
  include NewPlatformSetupDriving
  include ContentSecurityScanningHelpers

  let(:manager) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.update!(privacy: 'public', requires_invitation: false, allow_membership_requests: false)
    end
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after do
    Current.platform = nil
  end

  # Platforms are essential test tables, so drafts from earlier examples stay and fill the list.
  def remove_leftover_platforms
    ActiveRecord::Base.connection.disable_referential_integrity do
      BetterTogether::Platform.where(host: false).delete_all
    end
  end

  # The page scrolls smoothly, so a scroll still moving at capture time leaves outlines beside their fields.
  def settle_scroll(element_id)
    page.execute_script(<<~JS, element_id)
      document.documentElement.style.scrollBehavior = 'auto';
      window.scrollTo(0, 0);
      document.getElementById(arguments[0]).scrollIntoView({block: 'nearest'});
    JS
    page.evaluate_async_script('const done = arguments[0]; document.fonts.ready.then(() => setTimeout(done, 500));')
  end

  def screenshot_metadata(flow:, role:)
    {
      locale: I18n.default_locale,
      role:,
      feature_set: 'new_platform_setup',
      flow:,
      source_spec: self.class.metadata[:file_path]
    }
  end

  def advance_past_welcome
    find('#new-platform-setup-welcome-submit-btn').click
    expect(page).to have_css('#new_platform_platform_name', wait: 10, visible: :all)
  end

  def fill_in_platform_identity_and_submit(suffix:)
    fill_in 'new_platform_platform_name', with: "Tenant Platform #{suffix}"
    fill_in_trix_field 'new_platform_platform_description', with: 'A place where neighbors and friends support each other.'
    fill_in 'new_platform_platform_host_url', with: "https://tenant-#{suffix}.example.com"
    find('#new-platform-setup-platform-identity-submit-btn').click
    expect(page).to have_css('#new_platform_domain_hostname', wait: 10, visible: :all)
  end

  def skip_domain_step
    find('#new-platform-setup-domain-skip-btn').click
    expect(page).to have_css('#new_platform_steward_email', wait: 10, visible: :all)
  end

  def fill_in_steward_account_and_submit(suffix:)
    fill_in 'new_platform_steward_email', with: "steward-#{suffix}@example.com"
    fill_in 'new_platform_steward_password', with: '!StrongPass12345?'
    fill_in 'new_platform_steward_password_confirmation', with: '!StrongPass12345?'
    fill_in 'new_platform_steward_person_name', with: 'New Platform Steward'
    fill_in 'new_platform_steward_person_identifier', with: "steward-#{suffix}"
    fill_in_trix_field 'new_platform_steward_person_description', with: 'First steward of this new platform.'
    find('#new-platform-setup-steward-account-submit-btn').click
    expect(page).to have_current_path(%r{/invite_members\z}, wait: 10)
  end

  def send_one_invitation(suffix:)
    fill_in 'new_platform_invitation_invitee_email', with: "invitee-#{suffix}@example.test"
    find('#new-platform-setup-invite-members-submit-btn').click
    expect(page).to have_content("invitee-#{suffix}@example.test", wait: 10)
  end

  def skip_invite_members_step
    find('#new-platform-setup-invite-members-skip-btn').click
    expect(page).to have_current_path(%r{/storage\z}, wait: 10)
  end

  def keep_default_storage_step
    find('#new-platform-setup-storage-default-btn').click
    expect(page).to have_current_path(%r{/seed_import\z}, wait: 10)
  end

  def skip_seed_import_step
    find('#new-platform-setup-seed-import-skip-btn').click
    expect(page).to have_current_path(%r{/review_and_launch\z}, wait: 10)
  end

  it 'captures the publishing agreement offer on the identity step' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'new_platform_setup_publishing_agreement',
      device: :both,
      metadata: screenshot_metadata(flow: 'publishing_agreement', role: 'platform_manager'),
      callouts: [
        {
          id: 'publishing_agreement',
          selector: '#new-platform-publishing-agreement',
          title: 'Publishing agreement',
          bullets: ['Accept it here before choosing public or community privacy.']
        }
      ]
    ) do
      manager
      capybara_login_as_platform_manager
      visit better_together.new_platform_setup_path(locale: I18n.default_locale)
      advance_past_welcome
      expect(page).to have_css('#new-platform-publishing-agreement .agreement-modal-link', wait: 10)
    end
  end

  it 'opens the publishing agreement from the identity step' do
    manager
    capybara_login_as_platform_manager
    visit better_together.new_platform_setup_path(locale: I18n.default_locale)
    advance_past_welcome
    find('#new-platform-publishing-agreement .agreement-modal-link').click
    expect(page).to have_css('.modal.show #agreement_modal_frame', wait: 10)
  end

  # ---------------------------------------------------------------------------
  # Entry point — platforms#index "Provision New Platform" button
  # ---------------------------------------------------------------------------
  it 'captures the platforms index — Provision New Platform entry point' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'new_platform_setup_entry_point',
      device: :both,
      metadata: screenshot_metadata(flow: 'entry_point', role: 'platform_manager'),
      callouts: [
        {
          id: 'provision_button',
          selector: "a[href='#{better_together.new_platform_setup_path(locale: I18n.default_locale)}']",
          title: 'Provision New Platform',
          bullets: [
            'Starts the guided setup for a new platform.',
            'Only people allowed to create platforms see this button.'
          ]
        }
      ],
      narrative: {
        title: 'Platforms Index — Provision New Platform entry point',
        audience: %w[platform_manager developer],
        journey_step: 'As a platform manager, I open Platforms and see a "Provision New Platform" ' \
                      'button that starts the guided wizard, instead of the bare external-registration form.',
        callouts: [
          { id: 'provision_button', title: 'Provision New Platform',
            description: 'Routes to new_platform_setup_path, which creates a draft Platform + Wizard ' \
                         'and redirects into step 1 (welcome). Gated on policy(Platform.new).create? — ' \
                         'an instance, not the bare class, since PlatformPolicy#create? touches record.class.' }
        ],
        accessibility_notes: 'Rendered as a standard Bootstrap btn-primary link in the page header.'
      }
    ) do
      remove_leftover_platforms
      capybara_login_as_platform_manager
      visit better_together.platforms_path(locale: I18n.default_locale)
      expect(page).to have_link(href: better_together.new_platform_setup_path(locale: I18n.default_locale))
      expect(page).to have_no_content('pending.invalid')
    end
  end

  # ---------------------------------------------------------------------------
  # Step 1 — welcome
  # ---------------------------------------------------------------------------
  it 'captures the welcome step' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'new_platform_setup_welcome',
      device: :both,
      metadata: screenshot_metadata(flow: 'new_platform_setup_welcome', role: 'platform_manager'),
      callouts: [
        {
          id: 'progress_nav',
          selector: '#new-platform-setup-progress',
          title: 'Step progress',
          bullets: ['Shows every step and where you are now.']
        },
        {
          id: 'locale_select',
          selector: '#new_platform_setup_locale',
          title: 'Language',
          bullets: ['Choose the language for the rest of the setup and the new platform.']
        },
        {
          id: 'next_button',
          selector: '#new-platform-setup-welcome-submit-btn',
          title: 'Next',
          bullets: ['Goes to the next step. Nothing is saved yet.']
        }
      ],
      narrative: {
        title: 'New Platform Setup — Welcome',
        audience: %w[platform_manager platform_steward developer],
        journey_step: 'As a platform manager kicking off provisioning, I choose a locale and read what ' \
                      'the wizard is about to walk me through.',
        callouts: [
          { id: 'progress_nav', title: 'Step progress',
            description: 'Six named steps; the active one is bold and carries aria-current="step".' },
          { id: 'locale_select', title: 'Locale', description: 'Applies to the wizard UI and the new platform.' },
          { id: 'next_button', title: 'Next', description: 'Advances to platform_identity.' }
        ],
        accessibility_notes: 'Locale select has an aria-describedby help text; progress bar has an aria-label.'
      }
    ) do
      capybara_login_as_platform_manager
      visit better_together.new_platform_setup_path(locale: I18n.default_locale)
      expect(page).to have_css('#new_platform_setup_locale', wait: 10)
    end
  end

  # ---------------------------------------------------------------------------
  # Step 2 — platform_identity
  # ---------------------------------------------------------------------------
  it 'captures the platform_identity step' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'new_platform_setup_platform_identity',
      device: :both,
      metadata: screenshot_metadata(flow: 'new_platform_setup_platform_identity', role: 'platform_manager'),
      callouts: [
        {
          id: 'name_field',
          selector: '#new_platform_platform_name',
          title: 'Name',
          bullets: ['The name people will see for this platform.']
        },
        {
          id: 'host_url_field',
          selector: '#new_platform_platform_host_url',
          title: 'Web address',
          bullets: ['Replace the temporary address with the real one.']
        },
        {
          id: 'privacy_field',
          selector: '#new_platform_platform_privacy',
          title: 'Privacy',
          bullets: ['Choose who can visit the new platform.']
        },
        {
          id: 'time_zone_field',
          selector: '#new_platform_platform_time_zone',
          title: 'Time zone',
          bullets: ['Starts as UTC. Pick the time zone this community uses.']
        }
      ],
      narrative: {
        title: 'New Platform Setup — Platform Identity',
        audience: %w[platform_manager platform_steward developer],
        journey_step: 'As a platform manager, I replace the draft platform\'s placeholder name/host_url ' \
                      'with the real values and set its description, privacy, and time zone.',
        callouts: [
          { id: 'name_field', title: 'Name', description: 'Required; validated for presence.' },
          { id: 'host_url_field', title: 'Host URL',
            description: 'Required, format- and uniqueness-validated at the model level via NewPlatformIdentityForm.' },
          { id: 'privacy_field', title: 'Privacy', description: 'Maps to Platform#privacy enum.' },
          { id: 'time_zone_field', title: 'Time zone',
            description: 'Uses the shared iana_time_zone_select helper (slim_select_controller.js).' }
        ],
        accessibility_notes: 'Every field has an aria-describedby pointing at its help text; invalid fields ' \
                             'get is-invalid plus the shared wizard error summary (role="alert").'
      }
    ) do
      capybara_login_as_platform_manager
      visit better_together.new_platform_setup_path(locale: I18n.default_locale)
      advance_past_welcome
      expect(page).to have_css('#new_platform_platform_name', wait: 10)
      expect(page).to have_css('.ss-main', text: 'UTC', wait: 10)
      # On narrow screens the time zone field starts below the fold.
      settle_scroll('new_platform_platform_time_zone_help')
    end
  end

  # ---------------------------------------------------------------------------
  # Step 3 — domain (optional)
  # ---------------------------------------------------------------------------
  it 'captures the domain step' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'new_platform_setup_domain',
      device: :both,
      metadata: screenshot_metadata(flow: 'new_platform_setup_domain', role: 'platform_manager'),
      callouts: [
        {
          id: 'subdomain_field',
          selector: '#platform_domain_subdomain_label',
          title: 'Subdomain',
          bullets: ['Type a short name to put in front of the host address.']
        },
        {
          id: 'domain_buttons',
          selector: 'div:has(> #new-platform-setup-domain-skip-btn)',
          title: 'Add it or skip',
          bullets: ['Add the address and continue, or skip and add one later.']
        }
      ],
      narrative: {
        title: 'New Platform Setup — Domain (optional)',
        audience: %w[platform_manager platform_steward developer],
        journey_step: 'As a platform manager, I optionally attach a subdomain or a client-owned custom ' \
                      'domain to the new platform, reusing the same picker introduced in PR #1677.',
        callouts: [
          { id: 'subdomain_field', title: 'Subdomain', description: 'Fills in the hostname field automatically.' },
          { id: 'domain_buttons', title: 'Add it or skip',
            description: 'Adding persists a PlatformDomain. A blank field or Skip advances without creating anything.' }
        ],
        accessibility_notes: 'Radio buttons and labels use matching for/id pairs; toggling reveals/hides ' \
                             'fields client-side via better-together--platform-domain-form.'
      }
    ) do
      capybara_login_as_platform_manager
      visit better_together.new_platform_setup_path(locale: I18n.default_locale)
      advance_past_welcome
      fill_in_platform_identity_and_submit(suffix: SecureRandom.hex(4))
      expect(page).to have_checked_field('platform_domain_kind_subdomain')
      expect(page).to have_field('platform_domain_subdomain_label')
      settle_scroll('platform_domain_kind_subdomain')
    end
  end

  # ---------------------------------------------------------------------------
  # Step 4 — steward_account
  # ---------------------------------------------------------------------------
  it 'captures the steward_account step' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'new_platform_setup_steward_account',
      device: :both,
      metadata: screenshot_metadata(flow: 'new_platform_setup_steward_account', role: 'platform_manager'),
      callouts: [
        {
          id: 'email_field',
          selector: '#new_platform_steward_email',
          title: 'Steward email',
          bullets: ['The first person in charge of the platform signs in with this.']
        },
        {
          id: 'password_field',
          selector: '#new_platform_steward_password',
          title: 'Password',
          bullets: ['Use the eye button to show or hide what you type.']
        },
        {
          id: 'person_name_field',
          selector: '#new_platform_steward_person_name',
          title: 'Full name',
          bullets: ['The name shown on the steward\'s profile.']
        }
      ],
      narrative: {
        title: 'New Platform Setup — Steward Account',
        audience: %w[platform_manager platform_steward developer],
        journey_step: 'As a platform manager, I create the first steward\'s login and profile, who will ' \
                      'be granted platform_steward and community_governance_council roles on the new platform.',
        callouts: [
          { id: 'email_field', title: 'Steward email', description: 'Devise User#email; validated for uniqueness.' },
          { id: 'password_field', title: 'Password',
            description: 'Devise password + confirmation, with a visibility toggle.' },
          { id: 'person_name_field', title: 'Person name', description: 'Start of the fields_for :person block.' }
        ],
        accessibility_notes: 'Password toggle button has aria-label + tooltip; all fields have aria-describedby.'
      }
    ) do
      capybara_login_as_platform_manager
      visit better_together.new_platform_setup_path(locale: I18n.default_locale)
      advance_past_welcome
      fill_in_platform_identity_and_submit(suffix: SecureRandom.hex(4))
      skip_domain_step
      expect(page).to have_css('#new_platform_steward_email', wait: 10)
    end
  end

  # ---------------------------------------------------------------------------
  # Step 5 — invite_members (optional), with one invitation already sent
  # ---------------------------------------------------------------------------
  it 'captures the invite_members step with one invitation already sent' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'new_platform_setup_invite_members',
      device: :both,
      metadata: screenshot_metadata(flow: 'new_platform_setup_invite_members', role: 'platform_manager'),
      callouts: [
        {
          id: 'invitee_email_field',
          selector: '#new_platform_invitation_invitee_email',
          title: 'Email address',
          bullets: ['Each person you add here gets an email invitation.']
        },
        {
          id: 'invite_buttons',
          selector: 'div:has(> #new-platform-setup-invite-members-skip-btn)',
          title: 'Send or continue',
          bullets: ['Send as many invitations as you like, or continue without any.']
        }
      ],
      narrative: {
        title: 'New Platform Setup — Invite Members (optional)',
        audience: %w[platform_manager platform_steward developer],
        journey_step: 'As a platform manager, I optionally send initial member invitations one at a time, ' \
                      'seeing the running list of sent invitations below the form.',
        callouts: [
          { id: 'invitee_email_field', title: 'Email address', description: 'Reuses the PlatformInvitation model.' },
          { id: 'invite_buttons', title: 'Send or continue', description: 'Same "advance without creating" pattern as domain.' }
        ],
        accessibility_notes: 'The sent-invitations list has an aria-label matching the section heading.'
      }
    ) do
      suffix = SecureRandom.hex(4)

      capybara_login_as_platform_manager
      visit better_together.new_platform_setup_path(locale: I18n.default_locale)
      advance_past_welcome
      fill_in_platform_identity_and_submit(suffix:)
      skip_domain_step
      fill_in_steward_account_and_submit(suffix:)
      send_one_invitation(suffix:)
      expect(page).to have_content("invitee-#{suffix}@example.test")
    end
  end

  # ---------------------------------------------------------------------------
  # Step 6 — storage (optional)
  # ---------------------------------------------------------------------------
  it 'captures the storage step' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'new_platform_setup_storage',
      device: :both,
      metadata: screenshot_metadata(flow: 'new_platform_setup_storage', role: 'platform_manager'),
      callouts: [
        { id: 'default', selector: '#new-platform-setup-storage-default-btn', title: "Host's storage",
          bullets: ['The usual choice. The host keeps the files.'] },
        { id: 'bucket', selector: '#new-platform-setup-storage-submit-btn', title: 'Your own storage',
          bullets: ['Used only after a test file can be saved, opened and removed.'] }
      ]
    ) do
      suffix = SecureRandom.hex(4)

      capybara_login_as_platform_manager
      visit better_together.new_platform_setup_path(locale: I18n.default_locale)
      advance_past_welcome
      fill_in_platform_identity_and_submit(suffix:)
      skip_domain_step
      fill_in_steward_account_and_submit(suffix:)
      skip_invite_members_step
      expect(page).to have_css('#new-platform-setup-storage-form', wait: 10)
    end
  end

  # ---------------------------------------------------------------------------
  # Step 7 — seed_import (optional)
  # ---------------------------------------------------------------------------
  it 'captures the seed_import step' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'new_platform_setup_seed_import',
      device: :both,
      metadata: screenshot_metadata(flow: 'new_platform_setup_seed_import', role: 'platform_manager'),
      callouts: [
        {
          id: 'packet_field',
          selector: '#seed_import_packet',
          title: 'Seed packet',
          bullets: ['Choose a packet, such as a full export from another host.']
        },
        {
          id: 'upload_btn',
          selector: '#new-platform-setup-seed-import-submit-btn',
          title: 'Upload and preview',
          bullets: ['Shows what the packet would add. Nothing changes yet.']
        },
        {
          id: 'skip_btn',
          selector: '#new-platform-setup-seed-import-skip-btn',
          title: 'Continue',
          bullets: ['Goes to the last step without importing anything.']
        }
      ],
      narrative: {
        title: 'New Platform Setup — Seed Import (optional)',
        audience: %w[platform_manager platform_steward developer],
        journey_step: 'As a platform manager, I optionally start the new platform from a seed packet, ' \
                      'reviewing a dry-run preview before anything is imported.',
        callouts: [
          { id: 'packet_field', title: 'Seed packet', description: 'A .tar.gz packet that follows the seed protocol.' },
          { id: 'upload_btn', title: 'Upload and preview', description: 'Runs the planner without writing.' },
          { id: 'skip_btn', title: 'Continue', description: 'Same "advance without importing" pattern as invite members.' }
        ],
        accessibility_notes: 'The file field has an explicit label and a described-by help text.'
      }
    ) do
      suffix = SecureRandom.hex(4)

      capybara_login_as_platform_manager
      visit better_together.new_platform_setup_path(locale: I18n.default_locale)
      advance_past_welcome
      fill_in_platform_identity_and_submit(suffix:)
      skip_domain_step
      fill_in_steward_account_and_submit(suffix:)
      skip_invite_members_step
      keep_default_storage_step
      expect(page).to have_css('#seed_import_packet', wait: 10)
    end
  end

  # A draft platform on the seed import step with an import already in the given state.
  def visit_seed_import_with(**attributes)
    capybara_login_as_platform_manager
    draft = drive_to_seed_import
    create(:better_together_seed_import, platform: draft, **attributes)
    visit better_together.new_platform_setup_step_seed_import_path(platform_id: draft.to_param, locale: I18n.default_locale)
  end

  it 'captures the seed_import step while importing, with counts' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'new_platform_setup_seed_import_importing',
      device: :both,
      metadata: screenshot_metadata(flow: 'new_platform_setup_seed_import_importing', role: 'platform_manager'),
      callouts: [{ id: 'progress', selector: '#seed-import-progress', title: 'Live progress',
                   bullets: ['The phase and the number of records done update without reloading.'] }]
    ) do
      visit_seed_import_with(status: 'planting')
      expect(page).to have_css('turbo-cable-stream-source[connected]', visible: :all, wait: 10)
      BetterTogether::Seeds::ImportProgress.new(BetterTogether::SeedImport.latest_first.first).call(1200, 7000)
      expect(page).to have_css('#seed-import-progress-count', text: '1200 / 7000', wait: 10)
    end
  end

  {
    'checking' => [{ status: 'previewing' }, '#seed-import-progress', 'Checking', 'The packet is being checked. You can wait here.',
                   'Checking the packet'],
    'preview' => [{ status: 'previewed',
                    report: { packet: 'site-content', mode: 'merge', created: 12, updated: 0, unchanged: 3, skipped_edited: 0, errors: [] } },
                  '#seed-import-plan', 'Preview', 'Nothing changes until you confirm the import.', 'Records to create'],
    'failed' => [{ status: 'failed', failure_reason: 'The stored packet could not be read.' },
                 '#seed-import-result', 'Why it failed', 'Read the reason, then try again.', 'did not complete']
  }.each do |state, (attributes, selector, title, bullet, shown)|
    it "captures the seed_import step while #{state}" do
      BetterTogether::CapybaraScreenshotEngine.capture(
        "new_platform_setup_seed_import_#{state}",
        device: :both,
        metadata: screenshot_metadata(flow: "new_platform_setup_seed_import_#{state}", role: 'platform_manager'),
        callouts: [{ id: state, selector:, title:, bullets: [bullet] }]
      ) do
        visit_seed_import_with(**attributes)
        expect(page).to have_css(selector, text: shown, wait: 10)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Step 8 — review_and_launch
  # ---------------------------------------------------------------------------
  it 'captures the seed_import step with an unfinished direct upload' do
    stub_s3_storage
    BetterTogether::CapybaraScreenshotEngine.capture(
      'new_platform_setup_seed_import_unfinished',
      device: :both,
      metadata: screenshot_metadata(flow: 'new_platform_setup_seed_import_unfinished', role: 'platform_manager'),
      callouts: [{ id: 'unfinished', selector: '#seed-import-unfinished', title: 'Resumable upload',
                   bullets: ['Choose the same file again to carry on where it stopped.'] }]
    ) do
      visit_seed_import_with(status: 'uploading', filename: 'packet.tar.gz')
      expect(page).to have_css('#seed-import-unfinished', wait: 10)
      page.execute_script("document.getElementById('seed-import-unfinished').scrollIntoView({block: 'center'})")
    end
  end

  it 'captures the seed_import step with files still waiting for a scan' do
    allow(BetterTogether::ContentSecurity::Configuration).to receive(:enabled?).and_return(true)
    BetterTogether::CapybaraScreenshotEngine.capture(
      'new_platform_setup_seed_import_waiting_files',
      device: :both,
      metadata: screenshot_metadata(flow: 'new_platform_setup_seed_import_waiting_files', role: 'platform_manager'),
      callouts: [{ id: 'waiting', selector: '#seed-import-files', title: 'Files still held',
                   bullets: ['Each file stays closed until its scan passes.'] }]
    ) do
      visit_seed_import_with(status: 'completed', report: { created: 12 })
      platform = BetterTogether::SeedImport.order(:created_at).last.platform
      scanned_file(platform, 'annual-report.pdf', 'pending_scan')
      scanned_file(platform, 'poster.pdf', 'review_required')
      visit better_together.new_platform_setup_step_seed_import_path(platform_id: platform.to_param, locale: I18n.default_locale)
      expect(page).to have_css('#seed-import-files-list', wait: 10)
      page.execute_script("document.getElementById('seed-import-files').scrollIntoView({block: 'center'})")
    end
  end

  it 'captures the review_and_launch step' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'new_platform_setup_review_and_launch',
      device: :both,
      metadata: screenshot_metadata(flow: 'new_platform_setup_review_and_launch', role: 'platform_manager'),
      callouts: [
        {
          id: 'edit_platform_identity',
          selector: 'section[aria-labelledby="review-platform-identity-heading"]',
          title: 'Platform details',
          bullets: ['Check what you entered. Each section has its own edit link.']
        },
        {
          id: 'edit_steward_account',
          selector: 'section[aria-labelledby="review-steward-account-heading"]',
          title: 'Steward account',
          bullets: ['The name and email of the person in charge.']
        },
        {
          id: 'launch_btn',
          selector: '#new-platform-setup-launch-btn',
          title: 'Launch',
          bullets: ['Finishes setup and launches the platform.']
        }
      ],
      narrative: {
        title: 'New Platform Setup — Review and Launch',
        audience: %w[platform_manager platform_steward developer],
        journey_step: 'As a platform manager, I review everything I entered across all five prior steps, ' \
                      'each with its own edit link back to that step, then confirm launch.',
        callouts: [
          { id: 'edit_platform_identity', title: 'Platform Identity recap',
            description: 'Name, description, host_url, privacy, time_zone.' },
          { id: 'edit_steward_account', title: 'Steward Account recap', description: 'Name + email summary.' },
          { id: 'launch_btn', title: 'Launch', description: 'POSTs to the launch_platform step action.' }
        ],
        accessibility_notes: 'Each recap section is aria-labelledby its own heading id; edit links have ' \
                             'distinct accessible names (verified in new_platform_setup_wizard_accessibility_spec.rb).'
      }
    ) do
      suffix = SecureRandom.hex(4)

      capybara_login_as_platform_manager
      visit better_together.new_platform_setup_path(locale: I18n.default_locale)
      advance_past_welcome
      fill_in_platform_identity_and_submit(suffix:)
      skip_domain_step
      fill_in_steward_account_and_submit(suffix:)
      skip_invite_members_step
      keep_default_storage_step
      skip_seed_import_step
      expect(page).to have_css('section[aria-labelledby="review-platform-identity-heading"]', text: "Tenant Platform #{suffix}")
      expect(page).to have_css('section[aria-labelledby="review-steward-account-heading"]', text: "steward-#{suffix}@example.com")
      expect(page).to have_css('#new-platform-setup-launch-btn', wait: 10)
    end
  end
end
