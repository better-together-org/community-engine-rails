# frozen_string_literal: true

require 'json'
require 'yaml'

module BetterTogether
  module E2E
    # Where the browser suite in spec/e2e runs. With E2E_TARGET_URL unset it is the local test app, with data built
    # by factories. Set to a listed live app, the same specs drive that app and touch it only through its screens.
    class Target
      class Refused < StandardError; end

      LIST = File.expand_path('../../e2e/targets.yml', __dir__)
      Account = Struct.new(:email, :password, :name, keyword_init: true)

      def self.current(env = ENV)
        new(url: env['E2E_TARGET_URL'].to_s.strip, accounts_file: env['E2E_ACCOUNTS_FILE'].to_s.strip, env:)
      end

      def initialize(url:, accounts_file: '', list: LIST, env: ENV)
        @env = env
        @url = url.chomp('/')
        @accounts_file = accounts_file
        @list = list
        validate! unless local?
      end

      attr_reader :url

      def local? = @url.empty?

      def catalog(key) = entry.fetch('catalog').fetch(key.to_s)

      def steward = account(accounts.fetch('steward'))

      # Each call hands out another member who has not been used in this run; a purchase needs a fresh one.
      def next_buyer
        pool.shift or raise Refused, 'no unused buyer left in E2E_ACCOUNTS_FILE'
      end

      # Whether a signed-out visitor can read this app's catalog. A private platform sends them to sign in.
      def public_catalog? = local? || entry.fetch('public_catalog', true)

      # One queue of buyers per accounts file for the whole process, since each example builds its own Target.
      def self.pools = @pools ||= {}

      private

      def pool
        self.class.pools[@accounts_file] ||= own_share(members).map { |data| account(data) }
      end

      # Parallel workers each take their own members, so two never buy as the same person.
      def own_share(list)
        workers = [@env.fetch('PARALLEL_TEST_GROUPS', '1').to_i, 1].max
        worker = [@env.fetch('TEST_ENV_NUMBER', '1').to_i, 1].max - 1
        list.select.with_index { |_member, index| index % workers == worker }
      end

      def validate!
        uri = URI.parse(@url)
        raise Refused, "a live target must be https, not #{@url}" unless uri.scheme == 'https'

        @host = uri.host
        raise Refused, "#{@host} is not listed in spec/e2e/targets.yml" unless listed.key?(@host)
        raise Refused, 'set E2E_ACCOUNTS_FILE to the accounts for this target' unless File.file?(@accounts_file)

        check_email_domains!
      end

      # Live apps send real mail, so every account must be in a domain we receive for.
      def check_email_domains!
        everyone = [accounts.fetch('steward'), *members]
        outside = everyone.map { |data| data.fetch('email') }.reject do |email|
          entry.fetch('email_domains').include?(email.split('@').last.to_s.downcase)
        end
        raise Refused, "#{outside.size} account(s) are outside the allowed email domains" if outside.any?
      end

      # A list of `buyers`, or one `member` for runs that need only one.
      def members = accounts['buyers'] || [accounts.fetch('member')]

      def listed = @listed ||= YAML.safe_load_file(@list)

      def entry = listed.fetch(@host)

      def accounts = @accounts ||= JSON.parse(File.read(@accounts_file))

      def account(data) = Account.new(email: data.fetch('email'), password: data.fetch('password'), name: data['name'])
    end
  end
end
