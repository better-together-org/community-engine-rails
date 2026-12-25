# frozen_string_literal: true

module BetterTogether
  # Live signals for one platform's seed import. The signed stream name alone is not enough: the subscriber must
  # also pass the import policy at the time of subscribing.
  class SeedImportChannel < ApplicationCable::Channel
    extend Turbo::Streams::StreamName
    include Turbo::Streams::StreamName::ClassMethods

    def subscribed
      stream_name = verified_stream_name_from_params
      return reject unless stream_name && allowed?(stream_name)

      stream_from stream_name
    end

    private

    def allowed?(stream_name)
      platform = GlobalID::Locator.locate(stream_name.split(':').first, only: BetterTogether::Platform)
      return false unless platform

      import = BetterTogether::SeedImport.new(platform:)
      BetterTogether::SeedImportPolicy.new(current_person&.user, import).show?
    end
  end
end
