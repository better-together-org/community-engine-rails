# frozen_string_literal: true

require 'rails_helper'

# ID-1, AL-1: a person sees which app is asking and can answer, accessibly, in every locale.
RSpec.describe 'Consent to sign in to another app', :accessibility, :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  %w[en es fr uk].each do |locale|
    it "asks for consent and passes axe in #{locale}" do
      capybara_login_as_platform_manager
      visit oidc_consent_path(locale:)

      expect(page).to have_css('#oidc-consent-allow')
      expect(page).to be_axe_clean.within('#oidc-consent')
                                  .according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
    end
  end
end
