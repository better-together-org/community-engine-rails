# frozen_string_literal: true

module Rack
  # Sets default Rack::Attack configuration
  # rubocop:disable-next Metrics/ClassLength
  class Attack
    ### Configure Cache ###

    # If you don't want to use Rails.cache (Rack::Attack's default), then
    # configure it here.
    #
    # Note: The store is only used for throttling (not blocklisting and
    # safelisting). It must implement .increment and .write like
    # ActiveSupport::Cache::Store

    rack_attack_redis = ENV.fetch('RACK_ATTACK_REDIS_URL', nil)
    rack_attack_pool_size = ENV.fetch('RACK_ATTACK_REDIS_POOL_SIZE', 5).to_i
    rack_attack_pool_timeout = ENV.fetch('RACK_ATTACK_REDIS_POOL_TIMEOUT', 5).to_f

    # Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
    if rack_attack_redis
      # ActiveSupport 8.0 still initializes ConnectionPool with a positional Hash,
      # which breaks with connection_pool 3.x keyword-only initialization.
      rack_attack_redis_pool = ConnectionPool.new(
        size: rack_attack_pool_size,
        timeout: rack_attack_pool_timeout
      ) do
        Redis.new(url: rack_attack_redis)
      end

      Rack::Attack.cache.store = ActiveSupport::Cache::RedisCacheStore.new(
        redis: rack_attack_redis_pool,
        pool: false
      )
    end

    safelist('allow monitors') do |req|
      # Substring match on the stable "Better Uptime Bot" token, not the full
      # UA string: BetterStack's own Chrome-version suffix drifts over time
      # (130.0.0.0 vs 74.0.3729.169 above are two real values already seen),
      # and an exact-string safelist silently stops matching on the next
      # drift -- resurrecting the nlvenues-style "we throttled our own
      # uptime monitor" regression.
      req.user_agent.to_s.include?('Better Uptime Bot')
    end

    # Known infrastructure (load balancers, uptime monitors, the operator's network) must never be
    # throttled or banned. Comma-separated CIDRs, e.g.
    #   RACK_ATTACK_SAFELIST_NETWORKS="10.45.20.0/24,142.93.157.196/32"
    # Only as reliable as req.ip: the proxy chain must pass the real client address in X-Forwarded-For.
    def self.safelisted_networks
      ENV.fetch('RACK_ATTACK_SAFELIST_NETWORKS', '').split(',').filter_map do |cidr|
        IPAddr.new(cidr.strip) if cidr.strip.present?
      rescue IPAddr::Error
        nil
      end
    end

    safelist('allow trusted networks') do |req|
      networks = Rack::Attack.safelisted_networks
      next false if networks.empty?

      begin
        client = IPAddr.new(req.ip.to_s)
        networks.any? { |network| network.include?(client) }
      rescue IPAddr::Error
        false
      end
    end

    ### Throttle Spammy Clients ###

    # If any single client IP is making tons of requests, then they're
    # probably malicious or a poorly-configured scraper. Either way, they
    # don't deserve to hog all of the app server's CPU. Cut them off!
    #
    # Note: If you're serving assets through rack, those requests may be
    # counted by rack-attack and this throttle may be activated too
    # quickly. If so, enable the condition to exclude them from tracking.

    # Throttle all requests by IP (60rpm)
    #
    # Key: "rack::attack:#{Time.now.to_i/:period}:req/ip:#{req.ip}"
    throttle('req/ip', limit: 300, period: 5.minutes, &:ip)

    ### MCP Endpoint Throttling ###

    # MCP tool invocations are compute-intensive (DB queries, policy evaluation).
    # Apply tighter per-IP limits than global request throttle.

    # Throttle all MCP requests by IP (60 per minute)
    throttle('mcp/ip', limit: 60, period: 1.minute) do |req|
      req.ip if req.path.start_with?('/mcp')
    end

    # A /mcp/sse GET opens a Server-Sent Events stream that holds a web-server
    # thread for the life of the connection. A well-behaved MCP client opens one
    # and keeps it; a client that reconnects every few seconds can exhaust the
    # thread pool and take the app down (INC 2026-08-27, communityengine.app
    # flapping). Cap new SSE stream opens hard, below the general mcp/ip limit.
    # 5/min still allowed a reconnect loop to hold multiple concurrent threads
    # before tripping; 2/min closes that gap while still allowing one open +
    # one legitimate reconnect per minute.
    throttle('mcp/sse/ip', limit: 2, period: 1.minute) do |req|
      req.ip if req.get? && req.path == '/mcp/sse'
    end

    # Challenge issuance is lightweight but public. Keep it available while preventing
    # challenge-spam from becoming a cache amplification path.
    throttle('bot_defense/challenges/ip', limit: 60, period: 1.minute) do |req|
      req.ip if req.path.include?('/bot-defense/challenges/') && req.get?
    end

    # The billing plan form asks the payment processor for option lists as a steward types.
    # Each uncached request is a processor API call, so cap it per IP (the controller also
    # caches results for a minute).
    throttle('billing/processor_options/ip', limit: 60, period: 1.minute) do |req|
      req.ip if req.get? && req.path.include?('/billing/processor_options')
    end

    # A buyer telling a seller they sent a payment made outside the platform. Each claim can notify
    # the seller, so cap it per IP (the service also limits claims per payment).
    throttle('billing/offline_claims/ip', limit: 20, period: 1.minute) do |req|
      req.ip if req.post? && req.path.match?(%r{/billing/orders/[^/]+/claim\z})
    end

    # A buyer adding a payment to an order. Each one can spend credit or open something for a seller to confirm.
    throttle('billing/order_payments/ip', limit: 20, period: 1.minute) do |req|
      req.ip if req.post? && req.path.match?(%r{/billing/orders/[^/]+/payments\z})
    end

    # Starting a payment creates a checkout session at the processor (an API call), so cap it per IP.
    throttle('billing/order_pay/ip', limit: 20, period: 1.minute) do |req|
      req.ip if req.post? && req.path.match?(%r{/billing/orders/[^/]+/pay\z})
    end

    # Making an order's invoice and receipt again renders and stores new PDFs each time, so cap it per IP.
    throttle('billing/order_documents/ip', limit: 10, period: 1.minute) do |req|
      req.ip if req.post? && req.path.match?(%r{/billing/(orders|sales)/[^/]+/documents/?\z})
    end

    # Emailing a receipt again sends a message with a PDF each time, so cap it per IP.
    throttle('billing/order_receipts/ip', limit: 10, period: 1.minute) do |req|
      req.ip if req.post? && req.path.match?(%r{/billing/orders/[^/]+/receipt/?\z})
    end

    # A steward searching for a person on a billing screen (store credit, sale in person), and giving credit. Cap searches so they
    # cannot be used to browse people in bulk, and grants because each one tells the holder.
    throttle('billing/people_lookup/ip', limit: 60, period: 1.minute) do |req|
      req.ip if req.get? && req.path.match?(%r{/billing/people/?\z})
    end
    throttle('billing/credit_grants/ip', limit: 20, period: 1.minute) do |req|
      req.ip if req.post? && req.path.match?(%r{/billing/credit_grants/?\z})
    end

    # Redeeming a promotion code. Guessing a code is the attack, so cap attempts per address (the service
    # also locks a person out after repeated failures).
    throttle('billing/promotion_redemptions/ip', limit: 10, period: 1.minute) do |req|
      req.ip if req.post? && req.path.match?(%r{/billing/promotion_redemptions/?\z})
    end

    # The signed-in person behind a billing request, read from the warden env. Per-person keys stop one
    # account spreading writes over many addresses, and stop a shared address (NAT) from sharing one budget.
    # Signed-out requests fall back to the address.
    def self.billing_actor_key(req)
      user = req.env['warden']&.user
      user ? "user:#{user.id}" : "ip:#{req.ip}"
    end

    # One write route, throttled per address and per person: <name>/ip and <name>/user.
    def self.billing_write_throttle(name, ip_limit:, user_limit:, period: 1.minute, &match)
      throttle("billing/#{name}/ip", limit: ip_limit, period:) { |req| req.ip if match.call(req) }
      throttle("billing/#{name}/user", limit: user_limit, period:) { |req| billing_actor_key(req) if match.call(req) }
    end

    # Placing an order reserves plan capacity and tells the seller, so a buyer looping on checkout is cheap to do and noisy.
    billing_write_throttle('checkout', ip_limit: 20, user_limit: 10) do |req|
      req.post? && req.path.match?(%r{/billing/checkout/?\z})
    end

    # A walk-up sale can email a typed address, so it is capped hard per address and per steward.
    billing_write_throttle('walk_up_sales', ip_limit: 20, user_limit: 10) do |req|
      req.post? && req.path.match?(%r{/billing/walk_up_sales?/?\z})
    end

    # A seller recording money given back for a sale.
    billing_write_throttle('sale_refunds', ip_limit: 20, user_limit: 10) do |req|
      req.post? && req.path.match?(%r{/billing/sales/[^/]+/refund/?\z})
    end

    # A seller confirming, refusing, clearing or bouncing a payment made outside the platform. Batches are normal
    # at a till, so these limits are looser.
    billing_write_throttle('offline_payment_actions', ip_limit: 60, user_limit: 30) do |req|
      req.patch? && req.path.match?(%r{/billing/offline_payments/[^/]+/(receive|reject|clear|bounce)/?\z})
    end

    # Tax registration and agreement requirement writes are rare steward edits.
    billing_write_throttle('tax_registrations', ip_limit: 20, user_limit: 10) do |req|
      (req.post? || req.patch? || req.put?) && req.path.match?(%r{/billing/tax_registrations(/[^/]+)?/?\z})
    end
    billing_write_throttle('agreement_requirements', ip_limit: 20, user_limit: 10) do |req|
      (req.post? || req.delete?) && req.path.match?(%r{/billing/agreement_requirements(/[^/]+)?/?\z})
    end

    # Syncing a plan calls the payment processor each time.
    billing_write_throttle('plan_sync', ip_limit: 10, user_limit: 5) do |req|
      req.post? && req.path.match?(%r{/billing/plans/[^/]+/sync/?\z})
    end

    # Ticking a subscription's agreements records acceptances; coming back from a processor checkout syncs the order
    # with the processor each time.
    billing_write_throttle('subscription_agreements', ip_limit: 20, user_limit: 10) do |req|
      req.post? && req.path.match?(%r{/billing/subscriptions/[^/]+/accept_agreements/?\z})
    end

    # Changing a plan now can invoice or credit; cancelling an order releases stock; a refund request tells the seller.
    billing_write_throttle('subscription_plan_change', ip_limit: 20, user_limit: 10) do |req|
      req.post? && req.path.match?(%r{/billing/subscriptions/[^/]+/change_plan/?\z})
    end

    billing_write_throttle('order_cancel', ip_limit: 20, user_limit: 10) do |req|
      req.post? && req.path.match?(%r{/billing/orders/[^/]+/cancel/?\z})
    end

    billing_write_throttle('refund_request', ip_limit: 10, user_limit: 5) do |req|
      req.post? && req.path.match?(%r{/billing/orders/[^/]+/refund_requests/?\z})
    end

    billing_write_throttle('checkout_return', ip_limit: 30, user_limit: 15) do |req|
      req.get? && req.path.match?(%r{/billing/orders/[^/]+/checkout_return/?\z})
    end

    # Processor webhooks arrive from a few addresses, so the limit is high; it only stops a flood.
    throttle('billing/webhooks/ip', limit: 600, period: 1.minute) do |req|
      req.ip if req.post? && req.path.match?(%r{\A(/pay)?/webhooks/})
    end

    # Throttle MCP tool call POSTs more aggressively (10 per minute -- tightened
    # from 30 as part of the 2026-09 federation/MCP hardening; a legitimate
    # single-agent tool-call sequence rarely needs more than a few calls/min).
    throttle('mcp/tool-calls/ip', limit: 10, period: 1.minute) do |req|
      req.ip if req.path == '/mcp/messages' && req.post?
    end

    # Per-token MCP throttle (uses first 32 chars of Bearer token as key)
    throttle('mcp/token', limit: 120, period: 1.minute) do |req|
      if req.path.start_with?('/mcp')
        req.env['HTTP_AUTHORIZATION']&.sub(/^Bearer\s+/i, '')&.first(32)
      end
    end

    ### Prevent Brute-Force Login Attacks ###

    # The most common brute-force login attack is a brute-force password
    # attack where an attacker simply tries a large number of emails and
    # passwords to see if any credentials match.
    #
    # Another common method of attack is to use a swarm of computers with
    # different IPs to try brute-forcing a password for a specific account.

    # Throttle POST requests to /users/sign-in by IP address
    #
    # Key: "rack::attack:#{Time.now.to_i/:period}:logins/ip:#{req.ip}"
    throttle('logins/ip', limit: 5, period: 20.seconds) do |req|
      req.ip if req.path.include?('/users/sign-in') && req.post?
    end

    ### API Authentication Endpoint Throttling ###

    # Throttle API login endpoint by IP (5 requests per 20 seconds)
    throttle('api_logins/ip', limit: 5, period: 20.seconds) do |req|
      req.ip if req.path.include?('/api/auth/sign-in') && req.post?
    end

    # Throttle API registration endpoint by IP (3 requests per minute)
    throttle('api_registrations/ip', limit: 3, period: 1.minute) do |req|
      req.ip if req.path.include?('/api/auth/sign-up') && req.post?
    end

    # Throttle API password reset endpoint by IP (5 requests per minute)
    throttle('api_password_resets/ip', limit: 5, period: 1.minute) do |req|
      req.ip if req.path.include?('/api/auth/password') && req.post?
    end

    # Each call sends an email to an address the caller chooses.
    throttle('api_confirmations/ip', limit: 5, period: 1.minute) do |req|
      req.ip if req.path.include?('/api/auth/confirmation') && req.post?
    end

    # Throttle public membership request submissions by IP (5 requests per minute).
    # This endpoint is intentionally unauthenticated, so it needs a dedicated guard
    # even when host apps do not wire captcha enforcement yet.
    throttle('api_membership_requests/ip', limit: 5, period: 1.minute) do |req|
      req.ip if req.path.include?('/api/v1/membership_requests') && req.post?
    end

    # Throttle ActiveStorage direct-upload blob creation by IP (10 requests per minute).
    # This Rails-core endpoint has no auth of its own (ActiveStorage::DirectUploadsController
    # inherits from ActiveStorage::BaseController, not this app's ApplicationController) and
    # is intentionally reachable anonymously (e.g. Trix image attachments on the sign-up
    # form), so it needs its own dedicated guard against being used to spam free writes to
    # storage. 10/min accommodates attaching several images in one sign-up/edit session.
    throttle('direct_uploads/ip', limit: 10, period: 1.minute) do |req|
      req.ip if req.path == '/rails/active_storage/direct_uploads' && req.post?
    end

    # Throttle OAuth token endpoint by IP (10 requests per minute)
    throttle('oauth/token/ip', limit: 10, period: 1.minute) do |req|
      req.ip if req.path.include?('/oauth/token') && req.post?
    end

    # Throttle federation OAuth token endpoint by client_id (10 per minute per client).
    # Complements the IP-based throttle — prevents a single compromised or abusive
    # federation client from exhausting the token endpoint even across multiple IPs.
    throttle('oauth/token/client_id', limit: 10, period: 1.minute) do |req|
      req.params['client_id'].presence if req.path.include?('/oauth/token') && req.post?
    end

    ### Federation Content Feed Throttling ###

    # Throttle the federation content feed by Bearer token prefix (120 req/min per client).
    # Legitimate pull jobs fetch at most a few pages per minute; this stops a
    # misconfigured or hostile peer from hammering the export endpoint.
    throttle('federation/feed/token', limit: 120, period: 1.minute) do |req|
      if req.path.include?('/federation/content_feed')
        req.env['HTTP_AUTHORIZATION']&.sub(/^Bearer\s+/i, '')&.first(32)
      end
    end

    # Secondary IP-based guard for the federation feed (20 req/min per IP --
    # tightened from 60 to 6 as part of the 2026-09 federation hardening; a
    # ~7.5/min stuck-cursor pull loop tripped this same limit at 60 but not
    # early enough to matter. Raised from 6 to 20 in 2026-09-26 follow-up:
    # FederatedSyncScanJob dispatches a pull job for every eligible connection
    # back-to-back with no stagger, so two or more legitimate connections
    # pointed at the same remote host (observed: two separate connections
    # both syncing from newfoundlandlabrador.online) can land in the same
    # 1-minute window from this app's single outbound IP and trip the
    # per-connection-tuned 6/min cap even with no misbehaving peer involved.
    # Legitimate peers paginate a few pages/min at most per connection; bulk
    # sync goes through the authenticated federation/feed/token throttle at
    # 120/min instead, so this is still a meaningful ceiling well below that
    # and well below the original 60 that let the stuck-cursor bug run.
    throttle('federation/feed/ip', limit: 20, period: 1.minute) do |req|
      req.ip if req.path.include?('/federation/content_feed')
    end

    # Throttle POST requests to /users/sign-in by email param
    #
    # Key: "rack::attack:#{Time.now.to_i/:period}:logins/email:#{normalized_email}"
    #
    # Note: This creates a problem where a malicious user could intentionally
    # throttle logins for another user and force their login requests to be
    # denied, but that's not very common and shouldn't happen to you. (Knock
    # on wood!)
    throttle('logins/email', limit: 5, period: 20.seconds) do |req|
      if req.path.include?('/users/sign-in') && req.post?
        # Normalize the email, using the same logic as your authentication process, to
        # protect against rate limit bypasses. Return the normalized email if present, nil otherwise.
        # Devise posts user[email]; the bare email param is kept for API clients. The host is part
        # of the key so one platform's attempts never lock the same address out on another.
        raw = req.params['email'].presence || req.params.dig('user', 'email')
        email = raw.to_s.downcase.gsub(/\s+/, '').presence
        "#{req.host}:#{email}" if email
      end
    end

    ### Fail2Ban for PHP Files ###

    # Block requests for .php files, which are often targeted in WordPress attacks.
    blocklist('fail2ban/php-files') do |req|
      req.path.end_with?('.php')
    end

    # Block WordPress and common CMS probe paths.
    # After 3 hits in 10 minutes, block the IP for 5 minutes.
    blocklist('fail2ban/pentesters') do |req|
      Rack::Attack::Fail2Ban.filter("pentesters-#{req.ip}", maxretry: 3, findtime: 10.minutes,
                                                            bantime: 5.minutes) do
        CGI.unescape(req.query_string).include?('/etc/passwd') ||
          req.path.include?('/etc/passwd') ||
          req.path.include?('wp-admin') ||
          req.path.include?('wp-content') ||
          req.path.include?('wp-files') ||
          req.path.include?('wp-login') ||
          req.path.end_with?('.php')
      end
    end

    ### Fail2Ban for Scanner/Bot Probes ###

    # Block URL template placeholders used by SEO crawlers and vulnerability scanners
    # (e.g. /en/shop/[category]/*, /fr/blog/[year]/[month]/[slug]).
    # These are never valid app paths. After 2 hits in 5 minutes, block for 30 minutes.
    blocklist('fail2ban/url-template-probes') do |req|
      Rack::Attack::Fail2Ban.filter("url-template-#{req.ip}", maxretry: 2, findtime: 5.minutes,
                                                              bantime: 30.minutes) do
        req.path.match?(/[\[\]*]/)
      end
    end

    # Block path traversal attacks (/../, /..\ etc.). Block immediately for 1 hour.
    blocklist('fail2ban/path-traversal') do |req|
      Rack::Attack::Fail2Ban.filter("path-traversal-#{req.ip}", maxretry: 1, findtime: 10.minutes,
                                                                bantime: 1.hour) do
        req.path.include?('..') || CGI.unescape(req.path).include?('..')
      end
    end

    # Block header/URL injection probes (paths with embedded protocol strings).
    # Block immediately for 1 hour.
    blocklist('fail2ban/url-injection') do |req|
      Rack::Attack::Fail2Ban.filter("url-injection-#{req.ip}", maxretry: 1, findtime: 10.minutes,
                                                               bantime: 1.hour) do
        req.path.match?(/\s+https?:/i)
      end
    end

    # Block common vulnerability scanner paths (env leaks, git config, shell probes, etc.)
    # After 3 hits in 10 minutes, block for 1 hour.
    SCANNER_PATH_PATTERNS = %r{
      /\.env|/\.git/|/\.aws/|/\.ssh/|
      /etc/shadow|/proc/self|
      /var/log/|
      /phpinfo|/xmlrpc\.php|
      /actuator|
      /cgi-bin/
    }xi

    blocklist('fail2ban/vuln-scanner-paths') do |req|
      Rack::Attack::Fail2Ban.filter("vuln-scanner-#{req.ip}", maxretry: 3, findtime: 10.minutes,
                                                              bantime: 1.hour) do
        req.path.match?(SCANNER_PATH_PATTERNS)
      end
    end

    ### Custom Throttle Response ###

    # Deliberately 503, not 429 (revisited 2026-09-11 during the federation/MCP
    # hardening and kept as-is): a 429 confirms to a probing client that a
    # per-client rate limit exists and is individually tracked here -- an
    # enumeration signal we don't want to hand out. A 503 gives no such
    # confirmation. `Retry-After` is valid on a 503 too (RFC 9110), so it
    # still gives a well-behaved client (including our own federation pull
    # job) a concrete backoff hint without changing the status code.
    self.throttled_responder = lambda do |req|
      # The gem calls this with a Rack::Attack::Request (a Rack::Request
      # subclass), not the raw env hash -- match its own DEFAULT_THROTTLED_RESPONDER
      # (rack-attack lib/rack/attack/configuration.rb) access pattern: req.env[...],
      # not req[...] (Rack::Request does not support #[] env access).
      match_data = req.env['rack.attack.match_data'] || {}
      period = match_data[:period].to_i
      epoch = match_data[:epoch_time].to_i

      retry_after = period.positive? && epoch.positive? ? period - (epoch % period) : 60

      [503, # status
       { 'Retry-After' => retry_after.to_s }, # headers
       ['']] # body
    end

    self.blocklisted_responder = lambda do |_request|
      # Using 503 because it may make attacker think that they have successfully
      # DOSed the site. Rack::Attack returns 403 for blocklists by default
      [503, {}, ['Blocked']]
    end
  end
end
