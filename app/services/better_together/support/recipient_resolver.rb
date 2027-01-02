# frozen_string_literal: true

module BetterTogether
  module Support
    # Decides whose support staff answer a request. Members and guests are answered by their own
    # platform. Support staff of a hosted platform asking for help are answered by its operator.
    class RecipientResolver
      PERMISSION = 'manage_platform_support'

      def self.recipient_for(platform, person)
        return platform unless person&.permitted_to?(PERMISSION, platform)

        operator_for(platform) || platform
      end

      # The operator that can be reached from this install, or nil. An active association with
      # the support scope wins (direct before delegated, then oldest); otherwise the host platform.
      def self.operator_for(platform)
        associated_operator(platform) || host_operator(platform)
      end

      def self.associated_operator(platform)
        edges = BetterTogether::PlatformAssociation.authority.for_managed(platform).in_force
                                                   .transport_direct.order(:created_at)
        edges.select { |edge| edge.effective_scopes.include?('support') }
             .min_by { |edge| [edge.delegated_from_id ? 1 : 0, edge.created_at] }&.operator_platform
      end

      def self.host_operator(platform)
        return if platform.host?

        host = BetterTogether::Platform.find_by(host: true)
        host unless host == platform
      end

      private_class_method :associated_operator, :host_operator
    end
  end
end
