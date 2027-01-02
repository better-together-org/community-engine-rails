# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Support escalation DOM contract', :no_auth, :support_platforms, type: :request do
  let(:locale) { I18n.default_locale }
  let(:hostname) { 'tenant.mds.localhost' }
  let(:tenant) { create_platform_on_hostname(hostname) }
  let(:support_request) { create(:better_together_support_request, platform: tenant, requester: member.person) }

  def dom = Nokogiri::HTML(response.body)

  it 'keeps stable ids on the escalation form, the staff view and the operator tab' do
    create(:better_together_support_message, support_request:, author: member.person)

    on_hostname(hostname) do
      sign_in tenant_staff

      get better_together.support_queue_item_path(support_request, locale:)
      expect(dom.at_css('#escalate-support-request-btn')).to be_present

      get better_together.new_escalate_support_queue_item_path(support_request, locale:)
      %w[#new-support-escalation #support-escalation-form #support-escalation-messages
         #submit-support-escalation-btn #escalated-request-link].each { |id| expect(dom.at_css(id)).to be_present }

      get better_together.operator_support_queue_path(locale:)
      %w[#support-queue-tabs #support-queue-operator-tab #support-operator-empty
         #ask-operator-btn].each { |id| expect(dom.at_css(id)).to be_present }
    end
  end
end
