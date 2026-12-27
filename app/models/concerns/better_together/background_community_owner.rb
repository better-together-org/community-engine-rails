# frozen_string_literal: true

module BetterTogether
  # Include in a model whose primary community is plumbing: it carries memberships, calendars and permissions,
  # but is reached through the owner's own UI, never listed or managed as a community (see
  # docs/developers/systems/background_communities.md). Host apps include it too: `include
  # BetterTogether::BackgroundCommunityOwner` next to `has_community`.
  module BackgroundCommunityOwner
    extend ActiveSupport::Concern

    def self.included_in_models
      Rails.application.eager_load! unless Rails.application.config.eager_load
      ActiveRecord::Base.descendants.select do |model|
        model.include?(self) && !model.superclass.include?(self) && !model.abstract_class?
      end
    end
  end
end
