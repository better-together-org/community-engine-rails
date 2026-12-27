# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Second factor reset DOM contract', :as_platform_manager, type: :request do
  let(:locale) { I18n.default_locale }
  let(:host_platform) { BetterTogether::Platform.find_by(host: true) }

  it 'has stable ids on the manager page' do
    get better_together.platform_second_factor_resets_path(host_platform, locale:)

    %w[new-second-factor-reset-form second-factor-reset-email second-factor-reset-identity-check
       request-second-factor-reset-btn second-factor-resets-empty].each do |id|
      expect(parsed_response.at_css("##{id}")).to be_present, "missing ##{id}"
    end
  end

  it 'links to the page from the platform settings' do
    get better_together.edit_platform_path(host_platform, locale:)

    dom_id = ActionView::RecordIdentifier.dom_id(host_platform)
    expect(parsed_response.at_css("##{dom_id}_second_factor_resets_link")).to be_present
  end
end
