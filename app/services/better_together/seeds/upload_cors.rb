# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Lets the browser at one address send upload parts to a platform's bucket, keeping the bucket's other rules.
    module UploadCors
      MAX_AGE = 3600

      module_function

      # A key that may not manage the rules leaves them alone: the upload then works only if the owner allowed it.
      def allow_origin!(platform, origin)
        bucket = ActiveStorage::Blob.services.fetch(DirectUpload.service_name_for(platform)).bucket
        add_rule(bucket, origin)
      rescue Aws::S3::Errors::ServiceError => e
        Rails.logger.warn("Seed upload: CORS not set on #{bucket&.name}: #{e.class}")
      end

      def add_rule(bucket, origin)
        rules = rules_on(bucket)
        return if rules.any? { |rule| rule[:allowed_origins].include?(origin) && rule[:allowed_methods].include?('PUT') }

        rule = { allowed_origins: [origin], allowed_methods: ['PUT'], allowed_headers: ['*'], max_age_seconds: MAX_AGE }
        bucket.client.put_bucket_cors(bucket: bucket.name, cors_configuration: { cors_rules: rules + [rule] })
      end

      # Some stores answer an empty response, not an error, for a bucket with no rules.
      def rules_on(bucket)
        bucket.client.get_bucket_cors(bucket: bucket.name).cors_rules.to_a.map(&:to_h)
      rescue Aws::S3::Errors::NoSuchCORSConfiguration
        []
      end
    end
  end
end
