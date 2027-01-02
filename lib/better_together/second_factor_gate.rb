# frozen_string_literal: true

module BetterTogether
  # Every way of starting a session passes here. Someone with a second factor is signed straight
  # back out, and only their pending sign-in is kept, until a code is checked.
  module SecondFactorGate
    PENDING = 'better_together_second_factor_pending'
    PASSED = 'better_together_second_factor_passed'
    ENV_PASSED = 'better_together.second_factor_passed'
    MESSAGE = :second_factor_required
    PENDING_FOR = 5.minutes
    ATTEMPTS = 10
    ATTEMPTS_WINDOW = 15.minutes

    # Sends a browser whose sign-in was held on to the code page instead of the sign-in page.
    module FailureRedirect
      def respond
        return super unless warden_message == MESSAGE && !http_auth?

        redirect_to BetterTogether::Engine.routes.url_helpers.second_factor_challenge_path(locale: I18n.locale),
                    status: :see_other
      end
    end

    class << self
      def check(user, auth, opts) # rubocop:disable Metrics/AbcSize
        return unless user.try(:second_factor?)

        strategy = authenticating_strategy(auth, opts)
        return if strategy && !strategy.store?

        session = auth.raw_session
        return session[PASSED] = stamp(user) if auth.env[ENV_PASSED] == user.id || remembered?(strategy)
        return if session[PASSED] == stamp(user)

        hold(user, auth)
        auth.logout(opts[:scope])
        throw :warden, scope: opts[:scope], message: MESSAGE
      end

      # The person whose sign-in is waiting for a code, while it is fresh and the account may still sign in.
      def pending_user(session)
        pending = session[PENDING]
        return unless pending && Time.at(pending['at'].to_i) > PENDING_FOR.ago

        user = BetterTogether.user_class.find_by(id: pending['id'])
        user if user&.second_factor? && user.active_for_authentication?
      end

      # A manager of any platform that asks managers for a second factor still owes one, whichever
      # domain serves the request. So does anyone acting on a record (a platform) that asks for it.
      def enrolment_due?(user, methods = nil, record: nil)
        return false unless user && !user.try(:second_factor?) && BetterTogether::SecondFactorAccount.available?
        return false if provider_second_factor?(methods)

        record.try(:require_manager_second_factor) || manages_asking_platform?(user)
      end

      # One count per account, whichever way the code arrives.
      def attempt_allowed?(user)
        count = Rails.cache.increment(attempts_key(user), 1, expires_in: ATTEMPTS_WINDOW)
        count.nil? || count <= ATTEMPTS
      end

      def clear_attempts(user)
        Rails.cache.delete(attempts_key(user))
      end

      # Changes when the factor is set up again, so an older proof no longer counts.
      def stamp(user)
        [user.id, user.otp_enabled_at.to_i]
      end

      private

      # A trusted provider has already asked. 'otp' marks a code checked here, which no longer counts
      # once the factor it came from is gone.
      def provider_second_factor?(methods)
        methods = Array(methods)
        methods.include?('mfa') && !methods.include?('otp')
      end

      def manages_asking_platform?(user)
        person = user.person
        return false unless person

        memberships = BetterTogether::PersonPlatformMembership.where(member_id: person.id)
        platforms = BetterTogether::Platform.arel_table
        asks = Arel::Nodes::InfixOperation.new('@>', platforms[:settings],
                                               Arel::Nodes.build_quoted({ require_manager_second_factor: true }.to_json))
        BetterTogether::Platform.where(id: memberships.select(:joinable_id)).where(asks)
                                .any? { |platform| person.platform_manager?(platform) }
      end

      # A token strategy stores no session, and its token was only issued after a code was given.
      def authenticating_strategy(auth, opts)
        strategy = auth.winning_strategy
        strategy if opts[:event] == :authentication && strategy&.successful?
      end

      # Remember-me cookies made before the factor was turned on are cancelled at that moment,
      # so one that still restores a session was made after a code.
      def remembered?(strategy)
        strategy.instance_of?(::Devise::Strategies::Rememberable)
      end

      def hold(user, auth)
        auth.raw_session[PENDING] = {
          'id' => user.id, 'at' => Time.current.to_i, 'remember' => remember?(user),
          'methods' => BetterTogether::Oidc.sign_in_methods(auth)
        }
      end

      def remember?(user)
        ::Devise::TRUE_VALUES.include?(user.try(:remember_me))
      end

      def attempts_key(user)
        "better_together:second_factor_attempts:#{user.id}"
      end
    end
  end
end
