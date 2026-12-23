# frozen_string_literal: true

module BetterTogether
  # Carries the identity step's choices to the draft's placeholders: its community was created private and
  # named "New Platform <hex>", and that name would otherwise stay as the identifier and address slug.
  class DraftPlatformIdentity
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
      match_privacy(community)
      adopt_identifier(community)
      adopt_identifier(@platform)
    end

    private

    def rename_community(community)
      community.update!(name: @platform.name) if placeholder?(community.name)
    end

    # A platform's own community follows its privacy, as it does when both are first created.
    def match_privacy(community)
      community.update!(privacy: @platform.privacy) unless community.privacy == @platform.privacy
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
