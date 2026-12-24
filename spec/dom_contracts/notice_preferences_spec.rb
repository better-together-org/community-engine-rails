# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the notice switches and unsubscribe page that the docs screenshots target.
RSpec.describe 'Notice preferences DOM contract', :as_user, :notices, type: :request do # rubocop:disable RSpec/DescribeClass
  it 'renders one switch per notice kind on the settings page', :aggregate_failures do
    get better_together.settings_path(locale: I18n.default_locale)

    expect(response.body).to include('id="notice-preferences"')
    BetterTogether::NoticePreferences::ATTRIBUTES.each do |attribute|
      expect(response.body).to include("id=\"person_#{attribute}\"")
    end
  end

  it 'renders the unsubscribe confirmation form', :aggregate_failures do
    platform = BetterTogether::Platform.find_by(host: true)
    token = BetterTogether::NoticeUnsubscribeToken.generate(person: notice_member(platform).person,
                                                            kind: 'outage', platform:)

    get better_together.notice_unsubscribe_path(token:, locale: I18n.default_locale)

    expect(response.body).to include('id="notice-unsubscribe"', 'id="notice-unsubscribe-form"')
  end
end
