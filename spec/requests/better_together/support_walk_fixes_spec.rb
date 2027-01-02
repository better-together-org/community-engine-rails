# frozen_string_literal: true

require 'rails_helper'

# Findings of the support hub walk: notices link to the request, and refusals and statuses read properly.
RSpec.describe 'Support notices and wording', :as_user, :support_platforms do
  include ActiveJob::TestHelper

  let(:locale) { I18n.default_locale }
  let(:me) { BetterTogether::User.find_by!(email: 'user@example.test').person }
  let(:support_request) { create(:better_together_support_request, platform: host, requester: me) }

  it 'links an in-app support notice to the request' do
    BetterTogether::SupportReplyNotifier.with(record: support_request, support_request:, staff_side: false).deliver(me)
    perform_enqueued_jobs

    get better_together.notifications_path(locale:)

    link = Nokogiri::HTML(response.body).at_css(".notification h6 a[href*='#{support_request.id}']")
    expect(link).to be_present
    get link[:href]
    expect(response).to have_http_status(:ok)
  end

  it 'explains a refused support queue in every locale' do
    %i[en es fr uk].each do |available|
      expect(I18n.exists?('pundit.errors.queue', available, fallback: false)).to be(true)
      expect(I18n.exists?('better_together.support.staff_statuses.waiting_on_requester', available,
                          fallback: false)).to be(true)
    end
  end
end
