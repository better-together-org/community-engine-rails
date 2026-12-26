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

      response.etag = Digest::SHA256.hexdigest("#{feed_cache_key(last_modified_time)}#{identity_etag if protection}")
    end

    # Locale, format and reader, so no one is served another's language, format or copy.
    def feed_cache_key(last_modified_time)
      "#{@calendar.id}-#{last_modified_time}-#{I18n.locale}-#{request.format.symbol}-#{helpers.current_person&.id}"
    end

    # A download differs by reader, and must not stay fresh after someone changes their choice.
    def identity_etag
      "-#{helpers.identity_audience}-#{BetterTogether::PersonIdentity.cache_stamp}"
    end
  end
end
