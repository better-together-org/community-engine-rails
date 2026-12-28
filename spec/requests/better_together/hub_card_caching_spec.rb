# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'BetterTogether::Hub offer and request cards' do
  let(:locale) { I18n.default_locale }
  let(:owner) { find_or_create_test_user('hub-owner@example.test', 'SecureTest123!@#', :user) }
  let(:viewer) { find_or_create_test_user('hub-viewer@example.test', 'SecureTest123!@#', :user) }

  # Caching is off in the test environment, so turn it on to see what one viewer's render leaves behind.
  around do |example|
    perform_caching = ActionController::Base.perform_caching
    cache_store = ActionController::Base.cache_store
    ActionController::Base.perform_caching = true
    ActionController::Base.cache_store = :memory_store
    example.run
  ensure
    ActionController::Base.perform_caching = perform_caching
    ActionController::Base.cache_store = cache_store
  end

  before { configure_host_platform }

  def hub_page_for(user)
    sign_in user
    get better_together.hub_path(locale:)
    expect(response).to have_http_status(:ok)
    response.body
  end

  %w[offer request].each do |kind|
    it "builds the recent #{kind} card for each viewer" do
      record = create("better_together_joatu_#{kind}", creator: owner.person, name: "Owner only #{kind}")

      expect(hub_page_for(owner)).to include(record.name)
      expect(hub_page_for(viewer)).not_to include(record.name)
    end
  end
end
