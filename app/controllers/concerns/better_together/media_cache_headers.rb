# frozen_string_literal: true

module BetterTogether
  # Cache headers for stored media. Shared caches may keep only what a signed-out visitor may read.
  module MediaCacheHeaders
    extend ActiveSupport::Concern

    private

    # Records who may read this blob. Returns that answer, so authorization can stop early.
    def note_audience(anonymously_readable)
      @anonymously_readable = anonymously_readable
      # Set before streaming starts: a byte-range response commits its headers on the first write.
      shared_cacheable? ? mark_cache_scope : restrict_caching
      anonymously_readable
    end

    def shared_cacheable?
      @anonymously_readable && media_cache_policy_for_blob.public?
    end

    def restrict_caching
      response.headers['Cache-Control'] = BetterTogether::MediaCachePolicy::PRIVATE_CACHE_CONTROL
      response.set_header('X-BTS-Cache-Scope', BetterTogether::MediaCachePolicy::PRIVATE_SCOPE)
    end

    # The proxy controllers choose their cache headers after our callbacks run, so restricted media
    # has to be decided here or it goes out as public and immutable.
    def http_cache_forever(public: false, &)
      return super if shared_cacheable?

      restrict_caching
      yield
    end

    def apply_media_cache_headers
      return unless @blob.present? && !response.committed?
      return restrict_caching unless shared_cacheable?

      mark_cache_scope
    end

    def mark_cache_scope
      response.set_header('X-BTS-Cache-Scope', media_cache_scope)
    end

    # A person's picture can be taken back, so shared caches are told to treat it as private.
    def media_cache_scope
      taken_back = respond_to?(:revalidate_person_media?, true) && revalidate_person_media?

      taken_back ? BetterTogether::MediaCachePolicy::PRIVATE_SCOPE : BetterTogether::MediaCachePolicy::PUBLIC_SCOPE
    end

    def media_cache_policy_for_blob
      BetterTogether::MediaCachePolicy.for_blob(@blob)
    end
  end
end
