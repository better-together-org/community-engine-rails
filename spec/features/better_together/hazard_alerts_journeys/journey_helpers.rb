# frozen_string_literal: true

# Shared steps for the hazard alert acceptance walk (#2575). Checks are soft: each failure is
# recorded and the journey carries on, then fails at the end with the full list.

module HazardWalkHelpers
  PASSWORD = 'SecureTest123!@#'
  WCAG = %i[wcag2a wcag2aa wcag21a wcag21aa].freeze
  SIZES = { 'desktop' => { width: 1400, height: 1000, mobile: false },
            'mobile' => { width: 360, height: 780, mobile: true } }.freeze
  SHOTS = BetterTogether::Engine.root.join('docs/screenshots')
  LOG = BetterTogether::Engine.root.join('tmp/hazard_walk')

  def problems = @problems ||= []

  def note(message)
    problems << message unless problems.include?(message)
  end

  def check(label)
    yield
  rescue RSpec::Expectations::ExpectationNotMetError, Capybara::ElementNotFound,
         Selenium::WebDriver::Error::WebDriverError => e
    note("#{label}: #{e.class.name.split('::').last}: #{e.message.squish.truncate(300)}")
    nil
  end

  def finish(id)
    FileUtils.mkdir_p(LOG)
    File.write(LOG.join("#{id}.log"), problems.join("\n"))
    expect(problems).to be_empty, "#{id}:\n- #{problems.join("\n- ")}"
  end

  def cdp(command, **args) = page.driver.browser.execute_cdp(command, **args)

  def device(name)
    size = SIZES.fetch(name)
    cdp('Emulation.setDeviceMetricsOverride', **size, deviceScaleFactor: 1)
  end

  def scheme(name)
    cdp('Emulation.setEmulatedMedia', features: [{ name: 'prefers-color-scheme', value: name }])
  end

  def full_shot(id, name, size)
    directory = SHOTS.join(size, 'hazard_walk')
    FileUtils.mkdir_p(directory)
    stretch_viewport(size)
    sleep 0.3
    page.driver.browser.save_screenshot(directory.join("#{id}_#{name}.png").to_s)
    device(size)
  end

  # Just what a 360px phone screen shows, without stretching the page.
  def phone_shot(id, name)
    directory = SHOTS.join('mobile', 'hazard_walk')
    FileUtils.mkdir_p(directory)
    page.driver.browser.save_screenshot(directory.join("#{id}_#{name}.png").to_s)
  end

  # Home > hamburger > "Official alerts" at 360px, by tapping only.
  def reach_alerts_page_from_phone_menu(id)
    device('mobile')
    start_phone_home
    find('#top-nav .navbar-toggler').click
    expect(page).to have_css('#headerNav.show #hazard-alerts-nav-link')
    sleep 0.5
    phone_shot(id, 'phone_menu')
    find('#hazard-alerts-nav-link').click
    expect(page).to have_css('#hazard-alerts-page', wait: 20)
    device('desktop')
  end

  def start_phone_home
    visit '/en'
    expect(page).to have_css('#top-nav .navbar-toggler')
  end

  # A viewport as tall as the page: CDP's captureBeyondViewport hung headless Chrome here.
  def stretch_viewport(size)
    base = SIZES.fetch(size)
    height = page.evaluate_script('document.documentElement.scrollHeight').to_i
    cdp('Emulation.setDeviceMetricsOverride', **base, height: height.clamp(base[:height], 6000), deviceScaleFactor: 1)
  end

  def axe(label)
    expect(page).to be_axe_clean.according_to(*WCAG)
  rescue RSpec::Expectations::ExpectationNotMetError => e
    record_violations(label, e.message)
  end

  def record_violations(label, message)
    FileUtils.mkdir_p(LOG.join('axe'))
    File.write(LOG.join('axe', "#{label.tr(' /', '__')}.txt"), message)
    rules = message.scan(/^\s*\d+\) ([\w-]+):/).flatten.uniq
    selectors = message.scan(/Selector: (.+)$/).flatten.map(&:strip).uniq.first(6)
    note("axe #{label}: #{rules.join(', ')} [#{selectors.join(' | ')}]")
  end

  # Alert shapes arrive after the page does, so a map is not ready to capture until they are drawn.
  def wait_for_shapes(label)
    return unless page.has_css?('.hazard-alerts-map', wait: 0)

    check("#{label} map draws its areas") do
      expect(page).to have_css('.hazard-alerts-map path.leaflet-interactive', wait: 20)
    end
  end

  # Every area, or an open popup, must be inside its map at the current size.
  def map_fit(label)
    outside = page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll('.hazard-alerts-map')).filter((map) => map.offsetParent).flatMap((map) => {
        const box = map.getBoundingClientRect();
        const popup = map.querySelector('.leaflet-popup-content-wrapper');
        const items = popup ? [popup] : Array.from(map.querySelectorAll('path.leaflet-interactive'));
        return items.map((item) => item.getBoundingClientRect())
          .filter((r) => r.left < box.left - 2 || r.right > box.right + 2 || r.top < box.top - 2 || r.bottom > box.bottom + 2)
          .map((r) => `${popup ? 'popup' : 'area'} ${Math.round(r.left)}..${Math.round(r.right)} outside ${Math.round(box.left)}..${Math.round(box.right)}`);
      })
    JS
    note("map #{label}: #{outside.first(3).join('; ')}") if outside.any?
  end

  # Screenshot, axe and overflow check of the current state at desktop and 360px.
  def state(id, name, sizes: SIZES.keys, audit: true)
    wait_for_shapes("#{id}_#{name}")
    sizes.each do |size|
      device(size)
      sleep 0.8
      map_fit("#{id}_#{name} #{size}")
      full_shot(id, name, size)
      overflow = page.evaluate_script('document.documentElement.scrollWidth - document.documentElement.clientWidth')
      note("overflow #{id}_#{name} #{size}: page scrolls sideways by #{overflow}px") if overflow.to_i > 1
      axe("#{id}_#{name}_#{size}") if audit
    end
    device('desktop')
  end

  # The same state again with the device set to dark; the page follows it after a reload.
  def dark_state(id, name)
    scheme('dark')
    page.refresh
    check("#{id} dark theme applies") { expect(page).to have_css('html[data-bs-theme="dark"]') }
    yield if block_given?
    state(id, "#{name}_dark")
    scheme('light')
    page.refresh
  end

  def switch_locale(code)
    find('#localeDropdownMenuLink').click
    find("#locale-switcher a.dropdown-item[href*='/#{code}']", match: :first).click
    expect(page).to have_css("html[lang='#{code}']", wait: 15)
  end

  def start_home
    device('desktop')
    scheme('light')
    # The browser outlives an example and the areas response is cacheable for a minute.
    cdp('Network.enable')
    cdp('Network.setCacheDisabled', cacheDisabled: true)
    visit '/en'
    expect(page).to have_css('#main-nav')
  end

  # Signs in the way a person does: home page, header link, form. Asserts the name shown in the header.
  def sign_in_as(user)
    Capybara.reset_sessions!
    start_home
    find('#main-nav a[href*="/users/sign-in"]').click
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    click_button 'Sign In'
    check("sign in as #{user.email}") do
      expect(page).to have_css('#user-nav .identity-name', text: user.person.name, wait: 15)
    end
  end

  def signed_out
    Capybara.reset_sessions!
    start_home
    check('signed out header has no user menu') { expect(page).to have_no_css('#user-nav') }
  end

  def links_matching(pattern)
    page.evaluate_script('Array.from(document.querySelectorAll("a[href]")).map((a) => a.getAttribute("href"))')
        .grep(pattern).uniq
  end

  # Home > header "Official alerts" > the community's name, by clicking only.
  def reach_settlement(settlement)
    start_home
    find('#hazard-alerts-nav-link').click
    within('#hazard-alerts-settlements') { click_link settlement.name }
    expect(page).to have_css('h1.geography-settlement-name', text: settlement.name, wait: 20)
  end

  # Home > avatar menu > Host > Dashboard, by clicking only.
  def open_host_dashboard
    find('#userNavbarDropdownMenuLink').click
    within('#host-nav-item') { click_link 'Host' }
    link = find('#host-nav-item a', text: 'Dashboard', match: :first)
    href = link[:href]
    link.click
    # The seeded link is absolute (localhost:3000), which the test server does not answer. Harness only.
    visit URI(href).path unless page.has_css?('#geography-section', wait: 5)
    expect(page).to have_css('#geography-section', wait: 20)
  end

  def reach_alerts_page(settlement)
    reach_settlement(settlement)
    find('#hazard-alerts-view-all').click
    expect(page).to have_css('#hazard-alerts-page', wait: 15)
  end

  def tab_reaches?(selector, limit: 160)
    limit.times do
      page.driver.browser.action.send_keys(:tab).perform
      matches = page.evaluate_script("!!document.activeElement && document.activeElement.matches(#{selector.to_json})")
      return true if matches
    end
    false
  end

  def focus_visible?
    page.evaluate_script(<<~JS)
      (() => { const s = getComputedStyle(document.activeElement);
        return (s.outlineStyle !== 'none' && parseFloat(s.outlineWidth) > 0) || s.boxShadow !== 'none' ||
          s.textDecorationLine.includes('underline'); })()
    JS
  end

  def press(key) = page.driver.browser.action.send_keys(key).perform

  def keyboard(label, selector)
    check("keyboard #{label}") do
      expect(tab_reaches?(selector)).to be(true), "Tab never reached #{selector}"
      expect(focus_visible?).to be(true), "no visible focus on #{selector}"
    end
  end

  def missing_translations(label)
    found = page.all('.translation_missing', visible: :all, wait: 0).map(&:text)
    found += page.text.scan(/[Tt]ranslation missing:[^\n]*/)
    note("i18n #{label}: missing translations #{found.uniq.first(3).join('; ')}") if found.any?
  end

  def resident
    find_or_create_test_user('user@example.test', PASSWORD, :user)
  end

  def steward
    find_or_create_test_user('manager@example.test', PASSWORD, :platform_steward)
  end
end

RSpec.configure do |config|
  config.include HazardWalkHelpers, :hazard_walk
  # Clicks here are Turbo visits that keep the old page up until the response arrives, which on a
  # busy host takes longer than Capybara's 2s default; the next step then ran against the old page.
  config.around(:each, :hazard_walk) { |example| Capybara.using_wait_time(20) { example.run } }
  # The host platform row outlives examples and runs, so start each journey with alerts on.
  config.append_before(:each, :hazard_walk) do
    BetterTogether::Platform.where(host: true).find_each do |platform|
      platform.hazard_alerts_enabled = true
      platform.save!(validate: false)
    end
  end
end
