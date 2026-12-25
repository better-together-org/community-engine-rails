# frozen_string_literal: true

module BetterTogether
  # Live signals for one platform's seed import. The subscriber must present the page's signed stream name and pass
  # the import policy. Signals go to a prefixed stream whose name is never signed for a browser, so the signed name
  # hears nothing through Turbo's own channel.
  class SeedImportChannel < ApplicationCable::Channel
    extend Turbo::Streams::StreamName
    include Turbo::Streams::StreamName::ClassMethods

    PREFIX = 'seed_import_live'

    def self.broadcast_streamables(platform)
      [PREFIX, platform, :seed_import]
    end

    def subscribed
      stream_name = verified_stream_name_from_params
      return reject unless stream_name && allowed?(stream_name)

      stream_from "#{PREFIX}:#{stream_name}"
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
