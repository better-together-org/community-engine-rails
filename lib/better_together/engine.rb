# frozen_string_literal: true

require 'action_cable/engine'
require 'action_mailbox/engine'
require 'action_text/engine'
require 'active_storage/engine'
require 'active_storage_svg_sanitizer'
require 'active_storage_validations'
require 'activerecord-import'
require 'activerecord-postgis-adapter'
require 'better_together/column_definitions'
require 'better_together/identity_providers'
require 'better_together/identity_provider_credentials'
require 'better_together/invitation_registry'
require 'better_together/migration_helpers'
require 'better_together/generator_templates'
require 'better_together/profiling'
require 'better_together/friendly_id_slug_platform'
require 'better_together/host_authorization'
require 'better_together/platform_context_job_carrier'
require 'better_together/safe_outbound_host'
require 'better_together/signed_verifier_rotation'
require 'better_together/tenancy_audit'
require 'better_together/storage_resolver'
require 'better_together/storage/tenant_registry'
require 'better_together/storage/tenant_service'
require 'better_together/storage/usage'
require 'better_together/storage/platform_blobs'
require 'better_together/url_sanitizer'
require 'better_together/rails_8_1_jsonapi_resources_compat'
require 'bootstrap'
require 'dartsass-sprockets'
require 'devise'
require 'devise-i18n'
require 'devise/jwt'
require 'devise-two-factor'
require 'rqrcode'
require 'devise_zxcvbn'
require 'doorkeeper'
require 'doorkeeper/openid_connect'
require 'better_together/oidc'
require 'fast_mcp'
require 'font-awesome-sass'
require 'geocoder'
require 'groupdate'
require 'humanize_boolean'
require 'i18n-timezones'
require 'icalendar'
require 'ice_cube'
require 'importmap-rails'
require 'kaminari'
require 'noticed'
require 'premailer/rails'
require 'pg_search'
require 'rack/attack'
require 'redcarpet'
require 'omniauth/rails_csrf_protection'
require 'omniauth-github'
require 'omniauth-facebook'
require 'omniauth-google-oauth2'
require 'omniauth_openid_connect'
require 'reform/rails'
require 'ruby_llm'
require 'sidekiq-scheduler'
require 'simple_calendar'
require 'sprockets/railtie'
require 'stimulus-rails'
require 'translate_enum'
require 'turbo-rails'
require 'rack-mini-profiler' if BetterTogether::Profiling.enabled?
require 'memory_profiler' if BetterTogether::Profiling.enabled?
require 'stackprof' if BetterTogether::Profiling.enabled?

module BetterTogether
  # Engine configuration for BetterTogether
  class Engine < ::Rails::Engine # rubocop:disable Metrics/ClassLength
    engine_name 'better_together'
    isolate_namespace BetterTogether

    # Avoid registering nested lib directories as Zeitwerk roots. Doing so makes
    # files like lib/better_together/mcp/pundit_context.rb map to PunditContext
    # instead of BetterTogether::Mcp::PunditContext.
    config.autoload_paths = Array(config.autoload_paths) + ["#{root}/lib"]

    initializer 'better_together.zeitwerk_ignores', before: :set_autoload_paths do
      ignored_lib_paths = %w[generators rubocop tasks].map { |dir| root.join('lib', dir).to_s }
      ignored_lib_files = %w[lib/mobility/backends/attachments/backend.rb
                             lib/better_together/cookie_policy/rspec.rb].map { |file| root.join(file).to_s }

      Rails.autoloaders.each do |autoloader|
        autoloader.ignore(*ignored_lib_paths, *ignored_lib_files)
      end
    end

    # Add MCP tools and resources to autoload paths
    config.eager_load_paths = Array(config.eager_load_paths) + [
      "#{root}/lib",
      "#{root}/app/mailboxes",
      "#{root}/app/tools",
      "#{root}/app/resources",
      "#{root}/app/middleware"
    ]
    # Add routes directory to paths for draw() method
    config.paths['config/routes.rb'] = 'config/routes.rb'
    config.paths.add 'config/routes', glob: '**/*.rb'

    config.app_generators do |g|
      g.orm :active_record, primary_key_type: :uuid
      g.fixture_replacement :factory_bot, dir: 'spec/factories'
      g.test_framework :rspec
      g.templates << root.join('lib/templates').to_s
    end

    # The ActiveRecord generator classes can load before Rails reads the template paths,
    # so register the app and engine lib/templates on them explicitly.
    generators do
      BetterTogether::GeneratorTemplates.register(Rails.application.config.generators.templates)
    end

    config.before_initialize do
      require_dependency 'friendly_id'
      require_dependency 'mobility'
      require_dependency 'friendly_id/mobility'
      require_dependency 'jsonapi-resources'
      require_dependency 'importmap-rails'
      require_dependency 'public_activity'
      require_dependency 'pundit'
      require_dependency 'rack/cors'
    end

    default_url_options = {
      host: ENV.fetch('APP_HOST', 'localhost:3000'),
      protocol: ENV.fetch('APP_PROTOCOL', 'http')
    }

    routes.default_url_options =
      config.action_mailer.default_url_options =
        config.default_url_options =
          default_url_options

    config.time_zone = ENV.fetch('APP_TIME_ZONE', 'America/St_Johns')

    initializer 'better_together.configure_active_job' do |app|
      app.config.active_job.queue_adapter = :sidekiq
    end

    # Jobs and deliver_later mail run on the platform that queued them (see PlatformContextJobCarrier).
    initializer 'better_together.platform_context_jobs' do
      ActiveSupport.on_load(:active_job) { include BetterTogether::PlatformContextJobCarrier }
    end

    # Insert PlatformContextMiddleware early in the stack so Current.platform
    # is resolved for all requests — web, JSONAPI, and MCP — before any
    # controller action runs.
    # Every OpenID Connect request (discovery, JWKS, token) checks that its host is public.
    initializer 'better_together.openid_connect_ssrf_guard' do
      if defined?(::OpenIDConnect) && ::OpenIDConnect.respond_to?(:http_config)
        ::OpenIDConnect.http_config do |config|
          config.request :url_encoded if config.respond_to?(:request)
          config.use BetterTogether::SafeOutboundHost::Guard
        end
      end
    end

    # Accounts are per platform. A session (or token) for a user of another platform is dropped,
    # which also protects against a cookie domain misconfigured to span platform hosts.
    initializer 'better_together.warden_platform_guard' do
      Warden::Manager.after_set_user do |user, auth, opts|
        platform = ::Current.platform
        if platform && user.respond_to?(:platform_id) && user.platform_id.present? && user.platform_id != platform.id
          scope = opts[:scope]
          auth.logout(scope)
          throw :warden, scope:, message: :invalid
        end
      end
    end

    # Holds a sign-in until the second factor is given. Registered before the sign-in is recorded.
    initializer 'better_together.warden_second_factor' do
      require 'better_together/second_factor_gate'

      Warden::Manager.after_set_user except: :fetch do |user, auth, opts|
        BetterTogether::SecondFactorGate.check(user, auth, opts)
      end
      Warden::Manager.before_logout do |_user, auth, opts|
        auth.raw_session.delete(BetterTogether::SecondFactorGate::PASSED) if opts[:scope] == :user
      end
      ActiveSupport.on_load(:action_controller, run_once: true) do
        ::Devise::FailureApp.prepend(BetterTogether::SecondFactorGate::FailureRedirect)
      end
    end

    # When this session signed in, for the ID token's auth_time and a client's max_age.
    initializer 'better_together.warden_sign_in_time' do
      Warden::Manager.after_set_user except: :fetch do |user, auth, _opts|
        BetterTogether::Oidc.record_sign_in(user, auth)
      end
    end

    initializer 'better_together.platform_context_middleware' do |app|
      require root.join('app/middleware/better_together/platform_context_middleware').to_s
      app.middleware.use BetterTogether::PlatformContextMiddleware
    end

    # Platform-scoped redirects answer before routing, so they win over the pages catch-all.
    initializer 'better_together.redirect_middleware', after: 'better_together.platform_context_middleware' do |app|
      require root.join('app/middleware/better_together/redirect_middleware').to_s
      app.middleware.insert_after BetterTogether::PlatformContextMiddleware, BetterTogether::RedirectMiddleware
    end

    # Active platform domains are allowed hosts wherever the host app already restricts config.hosts.
    # Runs after the host app's own initializers (so its allow-list is final) and before the middleware
    # stack is built. A host app opts out with `BetterTogether.authorize_hosts_from_domains = false`.
    initializer 'better_together.host_authorization', before: :build_middleware_stack do |app|
      BetterTogether::HostAuthorization.install!(app.config.hosts) if BetterTogether.authorize_hosts_from_domains
    end

    # A platform's secondary domains redirect to its primary domain (see the middleware for the exemptions).
    initializer 'better_together.secondary_domain_redirect_middleware',
                after: 'better_together.platform_context_middleware' do |app|
      require root.join('app/middleware/better_together/secondary_domain_redirect_middleware').to_s
      app.middleware.insert_after BetterTogether::PlatformContextMiddleware,
                                  BetterTogether::SecondaryDomainRedirectMiddleware
    end

    # ActionDispatch::RemoteIp raises IpSpoofAttackError for malformed
    # X-Forwarded-For headers before Rack::Attack's scanner blocklists ever
    # run. Insert this guard immediately before RemoteIp so that traffic gets
    # a normal blocked response instead of an unhandled 500 reaching Sentry.
    # See app/middleware/better_together/spoofed_forwarded_for_guard_middleware.rb
    initializer 'better_together.spoofed_forwarded_for_guard_middleware' do |app|
      require root.join('app/middleware/better_together/spoofed_forwarded_for_guard_middleware').to_s
      app.middleware.insert_before ActionDispatch::RemoteIp, BetterTogether::SpoofedForwardedForGuardMiddleware
    end

    # Production delivery: gzip text responses, strip HTML comments, long-cache
    # fingerprinted assets. Each can be turned off with an environment variable.
    DELIVERY_COMPRESSIBLE_TYPES = %w[
      text/html text/css text/plain text/xml text/javascript application/javascript application/json
      application/xml application/rss+xml application/atom+xml image/svg+xml
    ].freeze

    initializer 'better_together.pdfjs_assets' do |app|
      require root.join('app/middleware/better_together/pdfjs_assets').to_s
      app.middleware.use BetterTogether::PdfjsAssets
    end

    initializer 'better_together.delivery_middleware' do |app|
      next unless Rails.env.production?

      %w[html_comment_stripper immutable_asset_cache].each do |name|
        require root.join("app/middleware/better_together/#{name}").to_s
      end

      unless ENV['BTS_DISABLE_RESPONSE_COMPRESSION'].present?
        app.middleware.insert_before 0, Rack::Deflater, include: DELIVERY_COMPRESSIBLE_TYPES
      end
      app.middleware.use BetterTogether::HtmlCommentStripper unless ENV['BTS_DISABLE_HTML_COMMENT_STRIPPING'].present?
      app.middleware.use BetterTogether::ImmutableAssetCache unless ENV['BTS_DISABLE_ASSET_CACHE_HEADERS'].present?
    end

    # Images below the fold should not block first paint. Hosts that set
    # image_loading themselves keep their value; the navbar logo opts out.
    initializer 'better_together.image_loading_default' do |app|
      app.config.action_view.image_loading ||= 'lazy'
      app.config.action_view.image_decoding ||= 'async'
    end

    # All BTS Docker images (dev/staging/production) install libvips, not ImageMagick —
    # ruby-vips is the corresponding image_processing backend gem. Without this, Rails
    # falls back to its mini_magick default and ActiveStorage variants raise a LoadError.
    # Per-platform storage: swap in the registry that builds services from StorageConfiguration rows and
    # stamp new blobs with the current platform's service. Runs after Rails registers its own blob hook.
    initializer 'better_together.tenant_storage', after: 'active_storage.services' do
      ActiveSupport.on_load(:active_storage_blob) { BetterTogether::Storage::TenantService.install! }
    end

    initializer 'better_together.active_storage_variant_processor' do |app|
      app.config.active_storage.variant_processor = :vips
    end

    # Belt-and-suspenders redaction: PlatformConnectionOauthCredentials never
    # logs the decrypted oauth_client_secret itself, but any raw exception
    # report or param dump that happens to include a PlatformConnection's
    # attributes (or a federation request's Authorization header) should not
    # print it either. See app/models/concerns/better_together/
    # platform_connection_oauth_credentials.rb for the encrypted-storage side.
    initializer 'better_together.filter_sensitive_federation_params' do |app|
      app.config.filter_parameters += %i[
        oauth_client_secret oauth_client_secret_digest client_secret authorization otp_attempt otp_secret otp_backup_codes
      ]
    end

    # Gate every OmniAuth request/callback by platform domain, after Warden and so ahead of the
    # strategies Devise appends later (session, flash and Warden are then available to the failure handler).
    initializer 'better_together.omniauth_platform_gate' do |app|
      require root.join('app/middleware/better_together/omniauth_platform_gate').to_s
      app.middleware.insert_after(Warden::Manager, BetterTogether::OmniauthPlatformGate)
    end

    initializer 'better_together.action_mailer' do |app|
      if Rails.env.development?
        app.config.action_mailer.show_previews = true
        app.config.action_mailer.preview_paths =
          app.config.action_mailer.preview_paths.to_a +
          [BetterTogether::Engine.root.join('spec/mailers/previews')]
      else
        app.config.action_mailer.show_previews = false
      end
    end

    # Add engine manifest to precompile assets in production
    initializer 'better_together.assets' do |app|
      # Ensure we are not modifying frozen arrays
      app.config.assets.precompile =
        app.config.assets.precompile.to_a + %w[better_together_manifest.js]
      app.config.assets.paths =
        app.config.assets.paths.to_a +
        [root.join('app', 'assets', 'images'),
         root.join('app', 'javascript'),
         root.join('vendor', 'javascript'),
         root.join('vendor', 'stylesheets'),
         root.join('vendor', 'javascripts')]
    end

    initializer 'better_together.i18n' do |app|
      app.config.i18n.available_locales = ENV.fetch('APP_AVAILABLE_LOCALES', 'en,fr,es,uk').split(',').map(&:to_sym)
      app.config.i18n.default_locale = ENV.fetch('APP_DEFAULT_LOCALE', :en).to_sym
      app.config.i18n.fallbacks = ENV.fetch('APP_FALLBACK_LOCALES', 'en,fr,es,uk').split(',').map(&:to_sym)
    end

    initializer 'better_together.importmap', before: 'importmap' do |app|
      # Ensure we are not modifying frozen arrays
      app.config.importmap.paths =
        app.config.importmap.paths.to_a + [Engine.root.join('config/importmap.rb')]
      app.config.importmap.cache_sweepers =
        app.config.importmap.cache_sweepers.to_a +
        [root.join('app/assets/javascripts'), root.join('app/javascript')]
    end

    initializer 'better_together.importmap.pins', after: 'importmap' do |app|
      if app.respond_to?(:importmap) && app.importmap
        app.importmap.pin 'better_together/application', to: 'better_together/application.js'
        # If you have multiple controllers or additional JavaScript files, pin them accordingly:
        app.importmap.pin_all_from 'better_together/controllers', under: 'better_together/controllers'
        # Add other specific pins as necessary
      else
        Rails.logger.warn "Importmap not initialized. Unable to pin 'better_together/application'."
      end
    end

    # Add custom logging
    initializer 'better_together.logging', before: :initialize_logger do |app|
      app.config.log_tags = %i[request_id remote_ip]
    end

    # Exclude postgis tables from database dumper
    initializer 'better_together.spatial_tables' do
      ::ActiveRecord::SchemaDumper.ignore_tables = %w[spatial_ref_sys] + ::ActiveRecord::SchemaDumper.ignore_tables
    end

    initializer 'better_together.mcp_defaults' do |app|
      unless app.config.respond_to?(:mcp)
        app.config.mcp = ActiveSupport::OrderedOptions.new
        app.config.mcp.excerpt_length = Integer(ENV.fetch('MCP_EXCERPT_LENGTH', 200))
        # Mirrors config/initializers/fast_mcp.rb, which mounts MCP from the same variable.
        app.config.mcp.enabled = ENV.fetch('MCP_ENABLED', Rails.env.development? || Rails.env.test?).to_s == 'true'
      end
    end

    # to_prepare re-runs after code reloads, so host themes survive the registry class being reloaded.
    initializer 'better_together.host_platform_themes' do |app|
      app.config.to_prepare do
        path = Rails.root.join('config/platform_themes.yml')
        if path.exist? && path != BetterTogether::PlatformThemeConfig::THEMES_PATH
          BetterTogether::PlatformThemeConfig.register_themes_from(path)
        end
      end
    end

    initializer 'better_together.turbo' do |app|
      app.config.action_view.form_with_generates_remote_forms = true
    end

    initializer 'better_together.append_migrations' do |app|
      begin
        next if Pathname.new(app.root).realpath == Pathname.new(root).realpath
      rescue Errno::ENOENT
        next if app.root.to_s == root.to_s
      end

      # Skip if the host app manages migrations via `rails better_together:install:migrations`.
      # Installed migrations carry the `.better_together.rb` suffix, signalling that the host
      # app tracks CE migrations independently.
      next if Dir.glob(app.root.join('db', 'migrate', '*.better_together.rb')).any?

      # Skip when running via this engine's own bin/rails or `rake` from the engine root
      # (e.g. `bin/dc-run rails db:migrate` against spec/dummy). In that mode Rails sets the
      # global ENGINE_ROOT constant, and ActiveRecord::Railtie's `db:load_config` task already
      # injects this engine's db/migrate path into DatabaseTasks.migrations_paths on its own
      # (see activerecord/lib/active_record/railtie.rb). Appending it here too would add the
      # same directory twice and raise ActiveRecord::DuplicateMigrationNameError.
      next if defined?(::ENGINE_ROOT)

      excludes = [root.join('worktrees').to_s, root.join('tmp').to_s]
      config.paths['db/migrate'].existent_directories.each do |expanded_path|
        next if excludes.any? { |ex| expanded_path.start_with?(ex) }
        next if app.config.paths['db/migrate'].include?(expanded_path)

        app.config.paths['db/migrate'] << expanded_path
      end
    end

    initializer 'better_together.content_security', after: :load_config_initializers do |app|
      content_security = ActiveSupport::OrderedOptions.new
      malware_scanning = ActiveSupport::OrderedOptions.new

      malware_scanning.enabled = ENV.fetch('BT_MALWARE_SCANNING_ENABLED', 'false') == 'true'
      malware_scanning.engine = ENV.fetch('BT_MALWARE_SCANNING_ENGINE', 'clamav')
      malware_scanning.host = ENV.fetch('BT_MALWARE_SCANNING_HOST', '127.0.0.1')
      malware_scanning.port = ENV.fetch('BT_MALWARE_SCANNING_PORT', 3310).to_i
      malware_scanning.timeout = ENV.fetch('BT_MALWARE_SCANNING_TIMEOUT', 10).to_f
      malware_scanning.max_stream_bytes = ENV.fetch('BT_MALWARE_SCANNING_MAX_STREAM_BYTES', 25.megabytes).to_i
      malware_scanning.fail_mode = ENV.fetch('BT_MALWARE_SCANNING_FAIL_MODE', 'hold_until_clean')
      malware_scanning.enabled_surfaces = ENV.fetch('BT_MALWARE_SCANNING_SURFACES', 'uploads').split(',').map(&:strip)

      content_security.malware_scanning = malware_scanning
      app.config.content_security = content_security
      BetterTogether.content_security = content_security
    end

    # Signed global ids (Action Text attachments) must verify whichever key digest the app booted with.
    config.after_initialize do |app|
      BetterTogether::SignedVerifierRotation.install!(app)
    end

    config.to_prepare do
      FriendlyId::Slug.include BetterTogether::FriendlyIdSlugPlatform
      ActiveStorage::Blobs::ProxyController.include BetterTogether::ContentSecurity::ActiveStorageGate
      ActiveStorage::Blobs::RedirectController.include BetterTogether::ContentSecurity::ActiveStorageGate
      ActiveStorage::Representations::ProxyController.include BetterTogether::ContentSecurity::ActiveStorageGate
      ActiveStorage::Representations::RedirectController.include BetterTogether::ContentSecurity::ActiveStorageGate
    end

    rake_tasks do
      load 'tasks/better_together_tasks.rake'

      Rake::Task['db:seed'].enhance do
        Rake::Task['better_together:load_seed'].invoke
      rescue RuntimeError
        Rake::Task['app:better_together:load_seed'].invoke
      end
    end
  end
end
