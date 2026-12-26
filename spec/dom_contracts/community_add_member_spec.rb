# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the community page's add-member modal.
RSpec.describe 'Community add member DOM contract', :as_user, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:creator) { BetterTogether::User.find_by(email: 'user@example.test').person }
  let(:community) { create(:community, creator: creator, privacy: 'public') }

  it 'keeps the modal, its person select and its role select', :aggregate_failures do
    get "/#{I18n.default_locale}/c/#{community.slug}"

    page_html = Nokogiri::HTML(response.body)
    expect(page_html.at_css('#addMemberModal')).to be_present
    expect(page_html.at_css('#member_select select')['name']).to eq('person_community_membership[member_id]')
    expect(page_html.at_css('#addMemberModal select[name="person_community_membership[role_id]"]')).to be_present
  end
end
