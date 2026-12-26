# frozen_string_literal: true

module BetterTogether
  # How people's own pictures differ from other stored media.
  module PersonMediaRules
    extend ActiveSupport::Concern

    private

    def always_shown?(record)
      host_brand_asset?(record) || public_credit_photo?(record)
    end

    # A credit shows the picture of someone who chose to be named, to signed-out readers too.
    def public_credit_photo?(record)
      record.is_a?(BetterTogether::Person) && person_attachment&.name == 'profile_image' &&
        BetterTogether::PersonPolicy.new(current_user, record).credit_photo_here?
    end

    # Someone may take their picture back, so theirs is checked on every use while that can
    # happen. Set here, where the proxy chooses its cache headers.
    def http_cache_forever(public: false, &)
      return super unless revalidate_person_media?

      expires_in(0, public: false, must_revalidate: true)
      yield if stale?(etag: [@blob.checksum, request.path], public: false)
    end

    def revalidate_person_media?
      choices_on? && person_attachment&.record.is_a?(BetterTogether::Person)
    end

    # Either rollout gate lets someone close what they had opened.
    def choices_on?
      BetterTogether::PersonIdentity.protection_on? ||
        BetterTogether::FeatureGate.rollout_for(BetterTogether::ProfileVisibility::FEATURE_KEY,
                                                platform: ::Current.platform) != 'off'
    end

    def person_attachment
      @blob.try(:attachments)&.first
    end
  end
end
