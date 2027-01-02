# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the storage step of the new-platform wizard.
RSpec.describe 'New platform setup storage step DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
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
  end

  it 'renders the default button and a labelled bucket form', :aggregate_failures do
    get better_together.new_platform_setup_step_storage_path(platform_id: draft.to_param, locale:)

    body = parsed_response
    expect(body.at_css('#new-platform-setup-storage-default-btn')).to be_present
    expect(body.at_css('form#new-platform-setup-storage-form[data-controller="better_together--storage-configuration-form"]')).to be_present
    %w[service_type endpoint bucket region access_key_id secret_access_key].each do |field|
      expect(body.at_css("label[for='storage_configuration_#{field}']")).to be_present
    end
    expect(body.at_css('#new-platform-setup-storage-submit-btn')).to be_present
  end
end
