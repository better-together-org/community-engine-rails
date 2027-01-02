# frozen_string_literal: true

require 'rails_helper'

# Outline buttons must meet AA contrast in dark mode.
RSpec.describe 'Dark mode outline buttons', :js, :skip_host_setup, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  before { configure_host_platform }

  it 'passes the colour contrast check for primary and secondary outlines' do
    visit better_together.support_path(locale: I18n.default_locale)
    expect(page).to have_css('#public-support-btn')
    page.execute_script(<<~JS)
      document.documentElement.setAttribute('data-bs-theme', 'dark');
      document.querySelector('#support-hub').insertAdjacentHTML('beforeend',
        '<button type="button" class="btn btn-outline-secondary" id="contrast-probe">Probe</button>');
    JS
    sleep 0.5 # Bootstrap fades button colours.

    expect(page).to be_axe_clean.within('#support-hub').checking_only(:'color-contrast')
  end
end
