# frozen_string_literal: true

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/second_factor_spec.rb'

require 'rails_helper'

RSpec.describe 'Documentation screenshots for the second factor', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :no_auth, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'
    configure_host_platform
  end

  def capture(name, annotated, callout, &)
    full_name = "#{name}#{'_annotated' if annotated}"
    result = BetterTogether::CapybaraScreenshotEngine.capture(
      full_name, device: :both,
                 metadata: { locale:, role: 'member', feature_set: 'sso', flow: 'second_factor',
                             source_spec: self.class.metadata[:file_path] },
                 callouts: annotated ? [callout] : [], &
    )
    expect(result[:desktop]).to end_with("docs/screenshots/desktop/#{full_name}.png")
  end

  # Signs in once per block run, so each device starts from a fresh account state.
  def open_second_factor
    BetterTogether::User.find_by(email: 'manager@example.test')&.remove_second_factor!
    capybara_login_as_platform_manager unless page.has_css?('#second-factor', wait: 0)
    visit better_together.second_factor_path(locale:)
    expect(page).to have_css('#second-factor-start', wait: 10)
  end

  # A member with a factor on, stopped between the password and the code.
  def open_challenge # rubocop:disable Metrics/AbcSize
    user = find_or_create_test_user('member@example.test', 'SecureTest123!@#', :user)
    user.remove_second_factor!
    user.start_second_factor_enrolment!
    user.confirm_second_factor!(ROTP::TOTP.new(user.otp_secret).at(Time.current))
    Capybara.reset_session!
    visit better_together.new_user_session_path(locale:)
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: 'SecureTest123!@#'
    find_field('user[password]').send_keys(:enter)
    expect(page).to have_css('#second-factor-challenge-form', wait: 10)
  end

  [false, true].each do |annotated|
    it "captures the sign-in code page#{' annotated' if annotated}" do
      capture('second_factor_challenge', annotated,
              { selector: '#second-factor-challenge-cancel [type="submit"]', title: 'Code or cancel', position: 'below',
                bullets: ['App code or backup code above.', 'Cancel starts over.'] }) do
        open_challenge
        expect(page).to have_css('#otp_attempt')
      end
    end

    it "captures the three steps#{' annotated' if annotated}" do
      capture('second_factor_off', annotated,
              { selector: '#second-factor-start', title: 'Set up', position: 'below', bullets: ['Starts enrolment.'] }) do
        open_second_factor
      end

      capture('second_factor_setup', annotated,
              { selector: '#second-factor-qr', title: 'Scan', position: 'below', bullets: ['Or type the key.'] }) do
        open_second_factor
        click_button(id: 'second-factor-start')
        expect(page).to have_css('#second-factor-qr svg')
      end

      capture('second_factor_backup_codes', annotated,
              { selector: '#second-factor-code-list', title: 'Save', position: 'above', bullets: ['Shown once.'] }) do
        open_second_factor
        click_button(id: 'second-factor-start')
        fill_in 'otp_attempt', with: ROTP::TOTP.new(find_by_id('second-factor-secret').text.delete(' ')).at(Time.current)
        click_button(id: 'second-factor-confirm')
        expect(page).to have_css('.second-factor-code', count: 10)
      end
    end
  end
end
