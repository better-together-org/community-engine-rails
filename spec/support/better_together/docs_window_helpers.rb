# frozen_string_literal: true

# Grows the docs screenshot window to the page, so long pages keep their header and are not cut off.
module DocsWindowHelpers
  DOCS_WINDOW_SIZES = {
    selenium_chrome_headless_docs_desktop: [1440, 1600],
    selenium_chrome_headless_docs_mobile: [430, 1400]
  }.freeze

  def fit_window_to_page
    height = evaluate_script('document.documentElement.scrollHeight + window.outerHeight - window.innerHeight')
    page.current_window.resize_to(page.current_window.size.first, height)
  end

  # The browsers are reused between examples, so put their sizes back.
  def restore_docs_windows
    DOCS_WINDOW_SIZES.each do |driver, size|
      Capybara.using_driver(driver) { page.current_window.resize_to(*size) }
    end
  end
end

RSpec.configure { |config| config.include DocsWindowHelpers }
