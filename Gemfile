# frozen_string_literal: true

source 'https://rubygems.org'
git_source(:github) { |repo| "https://github.com/#{repo}.git" }

ruby '3.4.13'

gemspec

gem 'asset_sync'
gem 'aws-sdk-s3', require: false

# bcrypt for secure password handling
gem 'bcrypt', '~> 3.1.22'
# Bootsnap for faster boot times
gem 'bootsnap', '>= 1.7.0', require: false

gem 'excon', '>= 1.5.0' # CVE-2026-54171: redact sensitive headers on redirect
gem 'fog-aws'

# Database adapter for PostgreSQL
gem 'pg', '>= 0.18', '< 2.0'
# Puma as the app server
gem 'puma', '~> 8.0'

# Pundit for authorization, custom fork for Better Together
gem 'pundit-resources', '~> 1.1.4', github: 'better-together-org/pundit-resources'

# Core Rails gem
gem 'rack-protection'

# SSRF protection for outbound HTTP requests
gem 'rails', "~> #{ENV.fetch('RAILS_VERSION', '8.1.4')}"
gem 'ssrf_filter', '~> 1.1'

# Redis for ActionCable and background jobs.
# The allowed redis range comes from Rails' actioncable (subscription_adapter/redis.rb):
# Rails <= 8.0 and 8.1.0-8.1.3 require redis < 6; Rails >= 8.1.4 allows < 7. Re-check it
# when Rails changes (bundle exec gem contents actioncable | grep adapter/redis.rb).
gem 'redis', Gem::Version.new(ENV.fetch('RAILS_VERSION', '8.1.4')) >= Gem::Version.new('8.1') ? '~> 6.0' : '~> 5.4'

gem 'rswag'

# Sidekiq 8.1 requires Rack >= 3.2, which is incompatible with the 7.2 CI lane.
gem 'sidekiq', ENV.fetch('RAILS_VERSION', '8.1.4').start_with?('7.2.') ? '~> 7.3.9' : '~> 8.1.1'
# connection_pool 3.x for current Rails; Rails 7.2.4+ (activesupport) requires connection_pool < 3.
gem 'connection_pool', ENV.fetch('RAILS_VERSION', '8.1.4').start_with?('7.2.') ? '~> 2.5' : '~> 3.0.2'

gem 'stackprof'

# Sitemap generation
gem 'sitemap_generator'

# Storext for easier json attributes, custom fork for Better Together
gem 'storext', github: 'better-together-org/storext'

# Uglifier for JavaScript compression
gem 'uglifier', '>= 1.3.0'

group :development, :test do
  # Debugger tool
  gem 'byebug', platforms: %i[mri mingw x64_mingw]
  # Faker for generating fake data
  gem 'faker'
  # FactoryBot for setting up test data
  gem 'factory_bot_rails'
  # Fuubar for fancy test progress bar
  gem 'fuubar'
  # Help with managing translation databasde
  gem 'i18n-tasks', '~> 1.1.2'
  # Pry for a powerful shell alternative to IRB
  # Parallel RSpec for running specs concurrently across multiple CPU cores
  gem 'parallel_rspec'
  gem 'pry'
  # RuboCop for static code analysis
  gem 'rubocop'
end

group :development do
  # Better errors for enhanced error pages (excluded from test to prevent marshal errors with parallel_rspec)
  gem 'better_errors'
  # Binding of caller provides pry console at breakpoints (excluded from test to prevent marshal errors)
  gem 'binding_of_caller'
  # Brakeman for static analysis security vulnerability scanning
  gem 'brakeman', require: false
  # Bundler audit for checking gem vulnerabilities
  gem 'bundler-audit', require: false
  # Facilitate I18n translation management
  gem 'i18n_generators'

  gem 'easy_translate'
  # Listen for file system changes
  gem 'listen', '>= 3.0.5', '< 3.11'
  # Rack mini profiler for performance profiling
  gem 'rack-mini-profiler'
  # Readline implementation for Ruby
  gem 'rb-readline'
  # Spring for fast Rails actions via pre-loading
  gem 'spring'
  # Spring watcher for file changes
  gem 'spring-watcher-listen', '~> 2.1.0'
  # Tracing tool
  gem 'rbtrace'
  # Web-console for an interactive console on exception pages
  gem 'web-console', '>= 3.3.0'
end

# Validates API responses against the generated OpenAPI document (see docs/developers/api_contract.md).
gem 'openapi_first', '~> 4.6', group: :test

group :test do
  # axe-core for accessibility testing
  gem 'axe-core-capybara'
  gem 'axe-core-rspec'
  gem 'axe-core-selenium'
  # Capybara for integration testing
  gem 'capybara', '>= 2.15'
  gem 'capybara-screenshot'
  # Generator testing utilities
  gem 'generator_spec'
  # WebMock for stubbing external HTTP requests in specs
  gem 'webmock'
  # Coveralls for test coverage reporting
  gem 'coveralls_reborn', '>= 1.0', require: false
  # Database cleaner for test database cleaning
  gem 'database_cleaner'
  gem 'database_cleaner-active_record'
  # # Easy installation and use of chromedriver to run system tests with Chrome
  # gem 'webdrivers'
  # Rails controller testing for assigns method
  gem 'rails-controller-testing'
  # Test profiling (RSpecDissect, FactoryProf, EventProf, StackProf); inert unless a *_PROF env var is set
  gem 'test-prof', require: false
  # RuboCop RSpec for RSpec-specific code analysis
  gem 'rubocop-capybara'
  gem 'rubocop-factory_bot'
  gem 'rubocop-rails'
  gem 'rubocop-rspec'
  gem 'rubocop-rspec_rails'
  # RSpec for unit testing
  gem 'faraday-retry'
  gem 'rspec'
  gem 'rspec-rebound'
  # RSpec Rails integration
  gem 'rspec-rails'
  # Selenium WebDriver for browser automation
  gem 'selenium-webdriver'
  # Shoulda Callback Matchers for testing callbacks
  gem 'shoulda-callback-matchers'
  # Shoulda Matchers for simplifying model tests
  gem 'shoulda-matchers'
  # SimpleCov for test coverage analysis
  gem 'simplecov', '>= 1.3.3', require: false
end
