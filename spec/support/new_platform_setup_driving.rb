# frozen_string_literal: true

# Walks the new platform wizard in a browser up to the storage or seed import step. Specs include this where they need
# those steps.
module NewPlatformSetupDriving
  def drive_to_seed_import(suffix: SecureRandom.hex(4))
    draft = drive_to_storage(suffix:)
    find('#new-platform-setup-storage-default-btn', wait: 10).click
    find('#seed_import_packet', wait: 10)
    draft
  end

  def drive_to_storage(suffix: SecureRandom.hex(4))
    visit better_together.new_platform_setup_path(locale: I18n.default_locale)
    find('#new-platform-setup-welcome-submit-btn', wait: 10).click
    submit_platform_identity(suffix)
    find('#new-platform-setup-domain-skip-btn', wait: 10).click
    submit_steward_account(suffix)
    find('#new-platform-setup-invite-members-skip-btn', wait: 10).click
    find('#new-platform-setup-storage-default-btn', wait: 10)
    BetterTogether::Platform.order(created_at: :desc).first
  end

  private

  def submit_platform_identity(suffix)
    fill_in 'new_platform_platform_name', with: "Tenant Platform #{suffix}"
    fill_in_trix_field 'new_platform_platform_description', with: 'A place where neighbors and friends support each other.'
    fill_in 'new_platform_platform_host_url', with: "https://tenant-#{suffix}.example.com"
    find('#new-platform-setup-platform-identity-submit-btn').click
  end

  def submit_steward_account(suffix)
    fill_in 'new_platform_steward_email', with: "steward-#{suffix}@example.com", wait: 10
    fill_in 'new_platform_steward_password', with: '!StrongPass12345?'
    fill_in 'new_platform_steward_password_confirmation', with: '!StrongPass12345?'
    fill_in 'new_platform_steward_person_name', with: 'New Platform Steward'
    fill_in 'new_platform_steward_person_identifier', with: "steward-#{suffix}"
    fill_in_trix_field 'new_platform_steward_person_description', with: 'First steward of this new platform.'
    find('#new-platform-setup-steward-account-submit-btn').click
  end
end
