# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for asking the operator',
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:manager) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:member) { find_or_create_test_user('user@example.test', 'SecureTest123!@#', :user) }
  let(:host_platform) { configure_host_platform }
  let(:support_request) do
    create(:better_together_support_request, platform: host_platform, requester: member.person,
                                             subject: 'My event page shows the wrong time', category: 'technical',
                                             status: 'in_progress').tap do |request|
      create(:better_together_support_message, support_request: request, author: member.person,
                                               body: 'The event starts at 7 pm but the page says 8 pm.')
    end
  end
  let(:escalation) do
    BetterTogether::Support::Escalation.new(parent: support_request, actor: manager.person,
                                            subject: 'Event times are one hour late',
                                            note: 'Event pages show times one hour late.').tap(&:call).request
  end

  # An operator for the platform being served, so it can be asked.
  def add_operator
    operator = BetterTogether::Platform.i18n.find_by(name: 'Community Network') ||
               create(:better_together_platform, type: 'BetterTogether::OperatorPlatform', name: 'Community Network')
    create(:better_together_platform_association, :active, operator_platform: operator, managed_platform: host_platform)
  end

  def operator_staff
    operator = escalation.recipient_platform
    BetterTogether::AccessControlBuilder.seed_data(platform: host_platform)
    person = create(:better_together_person)
    operator.person_platform_memberships.create!(
      member: person, role: BetterTogether::Role.find_default('platform_tech_support', platform: host_platform),
      status: 'active'
    )
    person
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    manager
    support_request
  end

  after { Current.platform = nil }

  def locale = I18n.default_locale

  # Captures the annotated and plain versions and returns their desktop file names.
  def capture_both(name, selector, role:, login:, path:)
    ['', '_plain'].map do |suffix|
      result = BetterTogether::CapybaraScreenshotEngine.capture(
        "#{name}#{suffix}", device: :both, callouts: callouts_for(name, selector, role, suffix),
                            metadata: { flow: name, role:, feature: 'support' }
      ) { show(login, path, selector) }
      File.basename(result[:desktop])
    end
  end

  def callouts_for(name, selector, role, suffix)
    suffix.empty? ? [{ selector:, title: name.tr('_', ' ').capitalize, bullets: [role] }] : []
  end

  # Scrolls instantly: a smooth scroll is still moving when the highlight is measured.
  def show(login, path, selector)
    send(login)
    visit path.call
    expect(page).to have_css(selector)
    page.execute_script("document.querySelector('#{selector}').scrollIntoView({block: 'center', behavior: 'instant'})")
  end

  def files(name) = ["#{name}.png", "#{name}_plain.png"]

  def capture_staff(name, selector, path)
    capture_both(name, selector, role: 'Support staff view', login: :capybara_login_as_platform_manager, path:)
  end

  it 'captures the button that asks the operator' do
    add_operator
    shots = capture_staff('support_escalation_button', '#escalate-support-request-btn',
                          -> { better_together.support_queue_item_path(support_request, locale:) })
    expect(shots).to eq(files('support_escalation_button'))
  end

  it 'captures the form' do
    add_operator
    shots = capture_staff('support_escalation_form', '#support-escalation-form',
                          -> { better_together.new_escalate_support_queue_item_path(support_request, locale:) })
    expect(shots).to eq(files('support_escalation_form'))
  end

  it 'captures what was asked of the operator' do
    add_operator
    escalation
    shots = capture_staff('support_queue_operator', '#support-operator-list',
                          -> { better_together.operator_support_queue_path(locale:) })
    expect(shots).to eq(files('support_queue_operator'))
  end

  it 'captures a platform with no operator' do
    shots = capture_staff('support_queue_no_operator', '#support-no-operator',
                          -> { better_together.operator_support_queue_path(locale:) })
    expect(shots).to eq(files('support_queue_no_operator'))
  end

  it 'captures what the member is told' do
    add_operator
    escalation
    BetterTogether::Support::StatusChange.call(request: escalation, status: 'resolved', actor: operator_staff)
    path = -> { better_together.support_request_path(support_request, locale:) }
    shots = capture_both('support_escalation_member', '#support-thread', role: 'Member view',
                                                                         login: :capybara_login_as_user, path:)
    expect(shots).to eq(files('support_escalation_member'))
  end
end
