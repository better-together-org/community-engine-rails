# frozen_string_literal: true

module BetterTogether
  # Gives a new-platform wizard draft its real name. The draft and its community are created with a
  # "New Platform <hex>" placeholder, which would otherwise stay as their identifier and address slug.
  class DraftPlatformNaming
    def self.call(platform)
      new(platform).call
    end

    def initialize(platform)
      @platform = platform
    end

    def call
      community = @platform.primary_community
      return unless community

      rename_community(community)
      adopt_identifier(community)
      adopt_identifier(@platform)
    end

    private

    def rename_community(community)
      community.update!(name: @platform.name) if placeholder?(community.name)
    end

    # Setting the identifier also sets the slug. A name with no usable characters keeps the placeholder.
    def adopt_identifier(record)
      base = @platform.name.to_s.parameterize.first(90)
      return if base.blank? || !placeholder?(record.identifier.to_s.tr('-', ' '))

      record.update!(identifier: free_identifier(record.class.base_class, base))
    end

    def placeholder?(value)
      value.to_s.downcase.start_with?(::BetterTogether::NewPlatformSetupController::PLACEHOLDER_PREFIX.downcase)
    end

    def free_identifier(model, base)
      candidate = base
      suffix = 1
      candidate = "#{base}-#{suffix += 1}" while model.exists?(identifier: candidate)
      candidate
    end
  end
end
