# frozen_string_literal: true

require 'rails_helper'

# A steward defines plans and what they give, a member gets it, and the steward sets usage limits.
RSpec.describe 'Billing e2e: plans, grants and quotas', :js, :no_auth, :skip_host_setup, retry: 0, type: :feature do # rubocop:disable RSpec/DescribeClass
  include_context 'with a billing e2e world'

  def add_grants_to(plan_name)
    open_record('plans', plan_name)
    %w[feature role storage].each do |kind|
      button = "#billing-grant-#{kind}-btn"
      before_count = all("[id^='grants_list'] li", wait: 0).size
      # The list offers community roles too, which a grant on the platform itself refuses.
      find('#billing-grant-role-role option[value^="platform_"]', match: :first).select_option if kind == 'role'
      click_and_confirm_if_asked(button)
      expect_notice
      open_record('plans', plan_name)
      expect(page).to have_css("[id^='grants_list'] li", count: before_count + 1, wait: 20)
    end
  end

  it 'defines a free plan with grants, which a member gets without paying', :aggregate_failures, story: %w[0.1 0.2 0.5 3.1] do
    member = buyer_account
    sign_in_to_target(steward_account)
    plan = create_plan(amount: '0')
    add_grants_to(plan)
    expect(page).to have_css("[id^='grants_list'] li", count: 3)

    sign_in_to_target(member)
    open_checkout_for(plan)
    choose_billing_address(state: 'Newfoundland')
    place_the_order
    expect(page).to have_no_css('#billing-offline-queue')
    eventually_shows(billing_path('entitlements'), plan, within: '#billing-entitlements-page')

    sign_in_to_target(steward_account)
    unlist_plan(plan)
  end

  it 'defines a paid plan, edits it, and lists and unlists it', :aggregate_failures, story: %w[0.1] do
    sign_in_to_target(steward_account)
    plan = create_plan(amount: '12.50')
    visit_billing('catalog')
    expect(page).to have_css('#billing-catalog-plans', text: plan)

    unlist_plan(plan)
    visit_billing('catalog')
    expect(page).to have_no_css('#billing-catalog-plans', text: plan)
  end

  it 'chooses how each quota is enforced and shows usage', :aggregate_failures, story: %w[0.4] do
    sign_in_to_target(steward_account)
    visit_billing('allowances')
    select_box = first("[id^='billing-allowance-mode-']")
    key = select_box[:id].delete_prefix('billing-allowance-mode-')
    was = select_box.value
    other = select_box.all('option').map { |option| option[:value] }.find { |value| value != was }

    [other, was].each do |mode|
      find("#billing-allowance-mode-#{key} option[value='#{mode}']").select_option
      click_button "billing-allowance-save-#{key}"
      expect_notice
      visit_billing('allowances')
      expect(find("#billing-allowance-mode-#{key}").value).to eq(mode)
    end
    expect(page).to have_css('#billing-allowances-table, #billing-allowances-empty')
  end

  it 'gives one person a higher limit without a plan, then takes it back', :aggregate_failures, story: %w[0.3] do
    member = buyer_account
    sign_in_to_target(steward_account)
    visit "/#{billing_locale}/host"
    grants_path = host_quota_grants_path
    visit "#{grants_path}/new"
    find("input[name='quota_grant[owner_type]'][value='BetterTogether::Person']").click
    pick_person_for_grant(member.name)
    reason = unique('quota override')
    find("select[name='quota_grant[quota_type]']").all('option')[1].select_option
    find("input[name='quota_grant[limit]']").set('4242')
    find("textarea[name='quota_grant[reason]']").set(reason)
    find('main form input[type=submit].btn-primary').click
    row = find('tr', text: '4,242', wait: 20)
    expect(row).to have_text(member.name)

    accept_confirm { row.find('form button, form input[type=submit]', match: :first).click }
    expect(page).to have_no_css('tr .badge.text-bg-success', text: 'Active', wait: 20) if target.local?
  end

  # rubocop:disable-next Metrics/AbcSize -- one step as a person does it
  def host_quota_grants_path
    if target.local?
      platform = BetterTogether::Platform.find_by!(host: true)
      return BetterTogether::Engine.routes.url_helpers.platform_quota_grants_path(platform, locale: billing_locale)
    end

    visit "/#{billing_locale}/host/platforms"
    expect(page).to have_css('main', wait: 20)
    name = target.catalog(:platform_name)
    within('main') { find('tr', text: name, match: :first).find('a.btn-outline-info').click }
    find("a[href$='/quota_grants']", match: :first)[:href].then { |href| URI.parse(href).path }
  end

  def pick_person_for_grant(name)
    find('select#quota_grant_person_id', visible: :all).find(:xpath, '..').find('.ss-main', match: :first).click
    find('.ss-content .ss-search input').set(name)
    find('.ss-content .ss-option', text: name, match: :first, wait: 20).click
  end
end
