# frozen_string_literal: true

module BetterTogether
  # How long a calendar download may be reused, and how a client learns that it changed.
  module CalendarFeedCaching
    extend ActiveSupport::Concern

    private

    # Private caching only (token-based auth). A protected download is checked every time.
    def apply_feed_lifetime
      return expires_in(1.hour, public: false) unless BetterTogether::PersonIdentity.protection_on?

      expires_in(0, public: false, must_revalidate: true)
    end

    # While names are protected the date alone cannot say a download is current.
    def apply_feed_validators(last_modified_time)
      protection = BetterTogether::PersonIdentity.protection_on?
      response.last_modified = last_modified_time if last_modified_time && !protection

      # Include locale and format so the wrong language or format is never served
      cache_key = "#{@calendar.id}-#{last_modified_time}-#{I18n.locale}-#{request.format.symbol}"
      cache_key += identity_etag if protection
      response.etag = Digest::SHA256.hexdigest(cache_key)
    end

    # A download differs by reader, and must not stay fresh after someone changes their choice.
    def identity_etag
      "-#{helpers.current_person&.id}-#{helpers.identity_audience}-#{BetterTogether::PersonIdentity.cache_stamp}"
    end
  end
end
