# frozen_string_literal: true

require 'rails_helper'

# ID-2, AL-1: a refused person is told why, accessibly, in every locale.
RSpec.describe 'Refused sign-in to another app', :accessibility, :as_user, :js, retry: 0 do
  %w[en es fr uk].each do |locale|
    it "explains the refusal and passes axe in #{locale}" do
      visit better_together.oidc_refusal_path(locale:, reason: 'not_a_member')

      expect(page).to have_css('#oidc-sign-in-refused .oidc-refusal-reason')
      expect(page).to be_axe_clean.within('#oidc-sign-in-refused')
                                  .according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
    end
  end
end
