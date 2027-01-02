# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the new quota grant form: one picker per owner type, each with its own name and id. Two fields
# with one name would send only the last, so the chosen person was lost.
RSpec.describe 'Quota grant form DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:host_platform) { BetterTogether::Platform.find_by(host: true) }

  it 'names the person and community pickers apart', :aggregate_failures do
    get better_together.new_platform_quota_grant_path(host_platform, locale: I18n.default_locale)

    expect(parsed_response.css('select#quota_grant_person_id[name="quota_grant[person_id]"]').size).to eq(1)
    expect(parsed_response.css('select#quota_grant_community_id[name="quota_grant[community_id]"]').size).to eq(1)
    expect(parsed_response.css('label[for="quota_grant_person_id"], label[for="quota_grant_community_id"]').size).to eq(2)
  end
end
