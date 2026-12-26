# frozen_string_literal: true

module BetterTogether
  # How people's own pictures differ from other stored media.
  module PersonMediaRules
    extend ActiveSupport::Concern

    private

    def always_shown?(record)
      host_brand_asset?(record) || public_credit_photo?(record)
    end

    # A credit shows the picture of someone who chose to be named, to signed-out readers too,
    # where the platform itself is public.
    def public_credit_photo?(record)
      record.is_a?(BetterTogether::Person) && person_attachment&.name == 'profile_image' &&
        record.credit_photo_public? && ::Current.platform&.privacy_public?
    end

    # Someone may take their picture back, so theirs is checked on every use while that can
    # happen. Set here, where the proxy chooses its cache headers.
    def http_cache_forever(public: false, &)
      return super unless revalidate_person_media?

      expires_in(0, public: false, must_revalidate: true)
      yield if stale?(etag: [@blob.checksum, request.path], public: false)
    end

    def revalidate_person_media?
      BetterTogether::PersonIdentity.protection_on? && person_attachment&.record.is_a?(BetterTogether::Person)
    end

    def person_attachment
      @blob.try(:attachments)&.first
    end
  end
end
