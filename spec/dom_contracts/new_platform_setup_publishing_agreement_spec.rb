# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'New platform identity step publishing agreement DOM contract', :as_platform_manager, type: :request do
  let(:locale) { I18n.default_locale }

  before do
    get better_together.new_platform_setup_path(locale:)
    platform = BetterTogether::Platform.order(created_at: :desc).first
    post better_together.new_platform_setup_step_update_welcome_path(platform_id: platform.to_param, locale:),
         params: { locale: locale.to_s }
    get better_together.new_platform_setup_step_platform_identity_path(platform_id: platform.to_param, locale:)
  end

  it 'offers the agreement in a stable container with the modal trigger' do
    container = Nokogiri::HTML(response.body).at_css('#new-platform-publishing-agreement')
    expect(container).to be_present
    link = container.at_css('a.agreement-modal-link')
    expect(link['data-agreement-mode']).to eq('direct_accept')
    expect(link['data-agreement-accept-url']).to be_present
  end
end
