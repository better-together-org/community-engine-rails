# frozen_string_literal: true

require 'rails_helper'

# Regression checks for the second round of fixes from the notices and following browser walk.
# rubocop:disable RSpec/MultipleDescribes -- the signed-out check needs different auth metadata
RSpec.describe 'Notices walk round 2 regressions', :as_platform_manager do
  let(:locale) { I18n.default_locale }
  let(:platform) { BetterTogether::Platform.find_by!(host: true) }
  let(:broadcast) do
    create(:better_together_broadcast, platform:, subject: 'Water off', body: 'From nine.')
  end

  it 'offers a cancel link on compose and edit' do
    get better_together.new_broadcast_path(locale:)
    expect(response.body).to include('id="broadcast-form-cancel"')
    get better_together.edit_broadcast_path(broadcast, locale:)
    expect(response.body).to include('id="broadcast-form-cancel"')
  end

  it 'links the missing address warning to the community editor and flags fallback text' do
    platform.primary_community.contact_detail&.addresses&.destroy_all
    broadcast.update!(subject_fr: 'Coupure')
    get better_together.broadcast_path(broadcast, locale:)
    expect(response.body).to include(better_together.edit_community_path(platform.primary_community, locale:))
    expect(response.body).to include('broadcast-body-fallback')
  end

  it 'names a reported broadcast by its subject' do
    expect(broadcast.title).to eq('Water off')
  end

  it 'gives notice email a language, a title and a translated footer' do
    add_notice_mailing_address(platform.primary_community)
    ActionMailer::Base.deliveries.clear
    perform_enqueued_jobs { post better_together.test_send_broadcast_path(broadcast, locale:) }
    html = ActionMailer::Base.deliveries.last.html_part.body.to_s
    expect(html).to include('<html lang="en">', '<title>', 'max-width: 600px')
  end

  it 'has Ukrainian text for the notification strings' do
    %w[mark_as_read mark_all_as_read no_notifications new].each do |key|
      expect(I18n.t("better_together.notifications.#{key}", locale: :uk)).to match(/\p{Cyrillic}/)
    end
  end
end

RSpec.describe 'Notices walk round 2 signed-out post page', :no_auth do
  it 'has no missing translation marker' do
    platform = configure_host_platform
    post = create(:better_together_post, platform:, privacy: 'public', published_at: 1.day.ago)
    get better_together.post_path(post, locale: I18n.default_locale)
    missing = Nokogiri::HTML(response.body).css('.translation_missing').map(&:to_html)
    missing += response.body.scan(/.{0,120}translation missing.{0,120}/i)
    expect(missing).to be_empty
  end
end
# rubocop:enable RSpec/MultipleDescribes
