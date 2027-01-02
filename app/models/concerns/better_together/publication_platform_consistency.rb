# frozen_string_literal: true

module BetterTogether
  # Publication records live on one platform: a new record takes its parent's platform,
  # and no parent or linked record may belong to another one.
  module PublicationPlatformConsistency
    extend ActiveSupport::Concern

    included do
      # prepend: runs before the request's platform is assigned as a default.
      before_validation :inherit_platform_from_parent, on: :create, prepend: true
      validate :linked_records_share_platform
      validate :stays_with_its_publisher, on: :update
    end

    private

    # The record that owns this one, and any other records that must share its platform.
    def platform_parent_name = raise(NotImplementedError)
    def platform_linked_names = [platform_parent_name]

    def inherit_platform_from_parent
      self.platform_id ||= public_send(platform_parent_name)&.platform_id
    end

    # A record never moves to another community's publication: managing where it is now
    # says nothing about where it would go.
    def stays_with_its_publisher
      errors.add(platform_parent_name, :cannot_move) if moved_to_another_publisher?
    end

    def moved_to_another_publisher? = raise(NotImplementedError)

    def linked_records_share_platform
      platform_linked_names.each do |name|
        other = public_send(name)&.platform_id
        errors.add(name, :not_the_publication_platform) if other && platform_id && other != platform_id
      end
    end
  end
end
