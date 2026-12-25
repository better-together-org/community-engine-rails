# frozen_string_literal: true

module BetterTogether
  # Base application controller for engine
  class ApplicationController < ActionController::Base # rubocop:todo Metrics/ClassLength
    # A fragment may name people, and members and outsiders are not told the same things.
    fragment_cache_key do
      [helpers.identity_audience, BetterTogether::PersonIdentity.cache_stamp] if BetterTogether::PersonIdentity.protection_on?
    end

    include ActiveStorage::SetCurrent
    include PublicActivity::StoreController
    include Pundit::Authorization
    include InvitationSessionManagement
    include MentionPrefetch
    include ConsentCookieSync
    include ThirdPartyTracking
    include Rails.application.routes.mounted_helpers

    protect_from_forgery with: :exception

    layout :determine_layout

    # Sign-in, sign-up and password flows carry tokens and are never measured by vendors.
    skip_third_party_tracking if: :devise_controller?

    around_action :with_current_platform_context
    before_action :check_platform_setup
    before_action :set_locale
    around_action :set_time_zone
    before_action :store_user_location!, if: :storable_location?
    before_action :authenticate_robot_request
    before_action :handle_debug_mode
    before_action :set_debug_headers

    before_action :set_platform_invitation
    before_action :check_platform_privacy
    before_action :sync_consent_cookie
    # The callback which stores the current location must be added before you authenticate the user
    # as `authenticate_user!` (or whatever your resource is) will halt the filter chain and redirect
    # before the location can be stored.

    before_action :authorize_mini_profiler_if_enabled

    rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
    rescue_from ActionController::RoutingError, with: :render_not_found
    rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized
    rescue_from StandardError, with: :handle_error

    helper_method :current_invitation, :default_url_options, :valid_platform_invitation_token_present?,
                  :turbo_native_app?, :view_preference, :current_robot, :robot_authenticated?
    helper Rails.application.routes.mounted_helpers

    attr_reader :current_robot

    def self.default_url_options
      super.merge(locale: I18n.locale)
    end

    def default_url_options
      super.merge(resolved_url_options).merge(locale: I18n.locale)
    end

    protected

    def bot_request?
      user_agent = request.user_agent&.downcase

      # List of common bot User-Agents
      bots = %w[
        googlebot bingbot slurp duckduckbot baiduspider yandexbot sogou
        exabot facebookexternalhit facebot ia_archiver betteruptime uptimerobot
      ]

      bots.any? { |bot| user_agent&.include?(bot) }
    end

    def authorize_mini_profiler_if_enabled
      return unless BetterTogether::Profiling.enabled?
      return unless defined?(Rack::MiniProfiler)
      return unless current_user&.host_platform_manager?

      Rack::MiniProfiler.authorize_request
    end

    def check_platform_setup
      host_platform = helpers.host_platform

      return if host_platform.persisted? && helpers.host_setup_wizard.completed?

      redirect_to setup_wizard_path
    end

    # rubocop:todo Metrics/PerceivedComplexity
    # rubocop:todo Metrics/MethodLength
    # rubocop:todo-next Metrics/AbcSize
    def set_platform_invitation # rubocop:todo Metrics/CyclomaticComplexity, Metrics/AbcSize, Metrics/MethodLength, Metrics/PerceivedComplexity
      # Only proceed if there's an invitation token in the URL or already in the session.
      return unless params[:invitation_code].present? || session[:platform_invitation_token].present?

      # Check if the session token has expired.
      if session[:platform_invitation_expires_at].present? && Time.current > session[:platform_invitation_expires_at]
        session.delete(:platform_invitation_token)
        session.delete(:platform_invitation_expires_at)
        return
      end

      token = params[:invitation_code].presence || session[:platform_invitation_token]

      return unless token.present?

      @platform_invitation = ::BetterTogether::PlatformInvitation.redeemable_on(Current.platform).pending.find_by(token: token)

      if params[:invitation_code].present? && @platform_invitation
        # On first visit with the invitation code, update the session with the token and a new expiry.
        session[:platform_invitation_token] = token
        session[:platform_invitation_expires_at] = calculate_platform_invitation_session_expiry(@platform_invitation)
      end

      if @platform_invitation
        # A guest link opens the platform's public content despite the privacy ceiling.
        Current.guest_platform = Current.platform
        # Set the locale based on the invitation record
        I18n.locale = @platform_invitation.locale if @platform_invitation.locale.present?
        session[:locale] = I18n.locale
      else
        ::BetterTogether::Invitation.audit_refused_redemption(token, Current.platform, channel: :web)
        session.delete(:platform_invitation_token)
        session.delete(:platform_invitation_expires_at)
      end
    end
    # rubocop:enable Metrics/MethodLength
    # rubocop:enable Metrics/PerceivedComplexity

    def current_invitation
      @platform_invitation
    end

    def robot_authenticated?
      current_robot.present?
    end

    def view_preference(key, default:, allowed:)
      preferences = session[:view_preferences] || {}
      value = preferences[key.to_s]

      allowed.include?(value) ? value : default
    end

    def check_platform_privacy
      return if helpers.host_platform.privacy_public?
      return if current_user
      return if current_robot
      return unless BetterTogether.user_class.any?
      return if valid_platform_invitation_token_present?

      flash[:error] = I18n.t('globals.platform_not_public')
      redirect_to new_user_session_path(locale: I18n.locale)
    end

    def valid_platform_invitation_token_present? # rubocop:todo Metrics/CyclomaticComplexity, Metrics/AbcSize, Metrics/PerceivedComplexity
      # Use the unified invitation session management from the concern
      valid_invitation_in_session?
    end

    # (Joatu-specific notification helpers are defined in BetterTogether::Joatu::Controller)

    private

    def pundit_user
      current_user || current_robot
    end

    def with_current_platform_context
      set_current_platform_context
      yield
    ensure
      reset_current_platform_context
    end

    def set_current_platform_context # rubocop:todo Metrics/AbcSize
      Current.platform_domain = BetterTogether::PlatformDomain.resolve(request.host)
      host_platform = BetterTogether::Platform.find_by(host: true)
      Current.host_platform = host_platform
      Current.platform = Current.platform_domain&.platform || host_platform
      Current.person = current_user&.person
      Current.robot = current_robot
      Current.agent = current_robot || Current.person
      ActiveStorage::Current.url_options = resolved_url_options
    end

    def reset_current_platform_context
      Current.reset
      ActiveStorage::Current.reset
    end

    def resolved_url_options
      uri = URI.parse(helpers.base_url)
      options = { host: uri.host }
      options[:protocol] = uri.scheme if uri.scheme.present?
      options[:port] = uri.port if uri.port.present? && ![80, 443].include?(uri.port)
      options
    end

    def handle_debug_mode # rubocop:todo Metrics/AbcSize
      # Check if debug session has expired (30 minutes)
      if session[:stimulus_debug_expires_at].present? && Time.current > session[:stimulus_debug_expires_at]
        session.delete(:stimulus_debug)
        session.delete(:stimulus_debug_expires_at)
      end

      # Set debug mode from params
      return unless params[:debug].present?

      if params[:debug] == 'true'
        session[:stimulus_debug] = true
        session[:stimulus_debug_expires_at] = 30.minutes.from_now
      else
        # Clear debug mode if debug=false or any other value
        session.delete(:stimulus_debug)
        session.delete(:stimulus_debug_expires_at)
      end
    end

    def set_debug_headers
      return unless helpers.stimulus_debug_enabled?

      # Prevent caching when debug mode is enabled
      response.headers['Cache-Control'] = 'no-cache, no-store, must-revalidate'
      response.headers['Pragma'] = 'no-cache'
      response.headers['Expires'] = '0'
    end

    def authenticate_robot_request # rubocop:todo Metrics/AbcSize
      return if current_user.present?

      token = request.headers['X-Better-Together-Robot-Token'].to_s.presence
      return unless token

      platform = BetterTogether::PlatformDomain.resolve(request.host)&.platform || BetterTogether::Platform.find_by(host: true)
      @current_robot = BetterTogether::Robot.authenticate_access_token(token, platform:)
      return if @current_robot.present?

      Rails.logger.warn("Rejected robot token for path=#{request.fullpath} ip=#{request.remote_ip}")
    end

    def disallow_robots
      view_context.content_for(:meta_robots, 'noindex,nofollow')
    end

    def render_not_found
      render 'errors/404', status: :not_found
    end

    # rubocop:todo-next Metrics/MethodLength
    def user_not_authorized(exception) # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
      action_name = exception.query.to_s.chomp('?')
      resource_name = if exception.record.is_a? Class
                        exception.record.name.underscore.pluralize
                      else
                        exception.record.class.to_s.underscore
                      end

      # Use I18n to build the message
      message = I18n.t("pundit.errors.#{action_name}", resource: resource_name.humanize)

      if request.format.turbo_stream?
        flash.now[:error] = message # Use flash.now for Turbo Stream requests
        render turbo_stream: [
          turbo_stream.replace('flash_messages', partial: 'layouts/better_together/flash_messages',
                                                 locals: { flash: })
        ]
      else
        flash[:error] = message # Use flash for regular redirects

        # For unauthenticated users, redirect to login
        if current_user.nil?
          redirect_to new_user_session_path(locale: I18n.locale)
        else
          redirect_back(fallback_location: home_page_path)
        end
      end
    end

    # rubocop:todo-next Metrics/MethodLength
    # Backtraces are opt-in (VERBOSE_TEST_EXCEPTIONS) to keep CI logs short; the
    # exception is re-raised below, so a failing example still shows its own trace.
    def warn_test_exception(exception)
      warn log_exception_details(exception, prefix: '[TEST][Exception]')
      return unless exception.backtrace && ENV['VERBOSE_TEST_EXCEPTIONS']

      warn exception.backtrace.first(15).join("\n")
    end

    def handle_error(exception) # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
      return user_not_authorized(exception) if exception.is_a?(Pundit::NotAuthorizedError)
      return render_not_found if exception.is_a?(ActiveRecord::RecordNotFound)

      warn_test_exception(exception) if Rails.env.test?
      raise exception unless Rails.env.production?

      log_exception_details(exception, prefix: '[PRODUCTION][Exception]')

      # call error reporting
      error_reporting(exception)

      return render_committed_format_error if response_format_already_committed?

      respond_to do |format|
        format.turbo_stream do
          # rubocop:todo-next Layout/LineLength
          flash.now[:error] = exception.message # Set the exception message as an error flash message for the current request
          render turbo_stream: turbo_stream.replace('flash_messages',
                                                    # rubocop:todo-next Layout/LineLength
                                                    partial: 'layouts/better_together/flash_messages', locals: { flash: })
        end
        format.html do
          flash[:error] = exception.message
          render 'errors/500', status: :internal_server_error
        end
      end
    end

    # A prior render earlier in this request (e.g. EventsController#show's .ics
    # branch calling render_event_ics, which sets response.content_type to
    # text/calendar) already committed the response's media type to something
    # outside html/turbo_stream. Re-negotiating with respond_to against that
    # committed type raises ActionController::RespondToMismatchError instead
    # of a clean error response, so skip straight to a plain response.
    def response_format_already_committed?
      media_type = response.media_type
      media_type.present? && media_type != Mime[:html].to_s && media_type != Mime[:turbo_stream].to_s
    end

    def render_committed_format_error
      head :internal_server_error
    end

    def error_reporting(exception)
      BetterTogether.report_error(exception, context: error_reporting_context)
    rescue StandardError => e
      Rails.logger.error("[PRODUCTION][ErrorReportingFailure] #{e.class}: #{e.message}")
    end

    def log_exception_details(exception, prefix:)
      msg = "#{prefix} #{exception.class}: #{exception.message} #{request_error_context}"

      Rails.logger.error(msg)
      Rails.logger.error(exception.backtrace.first(25).join("\n")) if exception.backtrace
      msg
    end

    def request_error_context
      "request_id=#{request.request_id} method=#{request.request_method} " \
        "path=#{request.fullpath} controller=#{controller_name} action=#{action_name} " \
        "user_id=#{current_user&.id || 'anonymous'}"
    end

    def error_reporting_context
      {
        request_id: request.request_id,
        request_method: request.request_method,
        path: request.fullpath,
        controller: controller_name,
        action: action_name,
        user_id: current_user&.id || 'anonymous',
        private_page: private_page?
      }
    end

    # Extract language from request header
    def extract_locale_from_accept_language_header
      return unless request.env['HTTP_ACCEPT_LANGUAGE']

      # scan returns [] (not nil) when the header doesn't start with two lowercase
      # letters (e.g. "*", "EN-US", or an empty string -- all seen from bots) --
      # `.first` is then nil, so guard before `.to_sym`.
      lg = request.env['HTTP_ACCEPT_LANGUAGE'].scan(/^[a-z]{2}/).first&.to_sym
      return nil unless lg

      lg.in?(I18n.available_locales) ? lg : nil
    end

    def set_locale
      locale = params[:locale] || # Request parameter
               session[:locale] || # Session stored locale
               helpers.current_person&.locale || # Model saved configuration
               extract_locale_from_accept_language_header || # Language header - browser config
               I18n.default_locale # Set in your config files, english by super-default

      locale = valid_locale_or_default(locale)

      I18n.locale = locale
      session[:locale] = locale # Store the locale in the session
    end

    # Every source set_locale reads from except the accept-language header is unvalidated
    # user input (or a value cached from it in the session) — an invalid locale raises
    # I18n::InvalidLocale as an unhandled 500 before any controller logic runs.
    def valid_locale_or_default(locale)
      return locale if I18n.available_locales.map(&:to_s).include?(locale.to_s)

      I18n.default_locale
    end

    # Set timezone for the duration of the request based on user/platform preferences
    def set_time_zone(&)
      tz = determine_timezone
      Time.use_zone(tz, &)
    end

    # Determine the appropriate timezone for the current request
    # Priority hierarchy: user timezone → platform timezone → app config → UTC
    def determine_timezone
      user_tz = current_user&.person&.time_zone.presence
      return user_tz if user_tz

      platform_tz = helpers.host_platform&.time_zone.presence
      return platform_tz if platform_tz

      app_tz = Rails.application.config.time_zone.presence
      return app_tz if app_tz

      'UTC'
    end

    # Its important that the location is NOT stored if:
    # - The request method is not GET (non idempotent)
    # - The request is handled by a Devise controller such as Devise::SessionsController as that could cause an
    #    infinite redirect loop.
    # - The request is an Ajax request as this can lead to very unexpected behaviour.
    # - The request is not a Turbo Frame request ([turbo-rails](https://github.com/hotwired/turbo-rails/blob/main/app/controllers/turbo/frames/frame_request.rb))
    def storable_location?
      request.get? &&
        is_navigational_format? &&
        !devise_controller? &&
        !request.xhr? &&
        !turbo_frame_request? &&
        !agreements_status_path?
    end

    def agreements_status_path?
      request.fullpath.include?('/agreements/status')
    end

    def store_user_location!
      # :user is the scope we are authenticating
      store_location_for(:user, request.fullpath)
    end

    def after_sign_in_path_for(resource)
      stored_location_for(resource) ||
        if resource.platform_manager?
          host_dashboard_path
        else
          BetterTogether.base_path_with_locale
        end
    end

    def after_sign_out_path_for(_resource_or_scope)
      BetterTogether.base_path_with_locale
    end

    # Calculate session expiry for platform invitation
    # Uses the earlier of: invitation.valid_until, session_duration_mins, or 1 hour default
    def calculate_platform_invitation_session_expiry(invitation)
      expiry_times = []

      # Add invitation's valid_until if present
      expiry_times << invitation.valid_until if invitation.valid_until.present?

      # Add session duration based on invitation's setting
      if invitation.respond_to?(:session_duration_mins) && invitation.session_duration_mins.present?
        expiry_times << invitation.session_duration_mins.minutes.from_now
      end

      # Default to configured session duration if no other limits set
      expiry_times << BetterTogether::Invitable.default_invitation_session_duration.from_now if expiry_times.empty?

      # Return the earliest expiry time
      expiry_times.min
    end

    helper_method :metric_viewable_type, :metric_viewable_id

    attr_accessor :metric_viewable

    def metric_viewable_type
      metric_viewable&.class&.name
    end

    def metric_viewable_id
      metric_viewable&.id
    end

    def determine_layout
      turbo_native_app? ? 'better_together/turbo_native' : 'better_together/application'
    end

    def turbo_native_app?
      request.user_agent.to_s.include?('Turbo Native')
    end
  end
end
