# frozen_string_literal: true

module BetterTogether
  # Models a person can follow or mute. A host app opts a model in by including this concern.
  module Followable
    extend ActiveSupport::Concern

    included do
      has_many :follows, as: :followable, class_name: 'BetterTogether::Follow', dependent: :destroy
    end

    def self.included_in_models
      included_module = self
      Rails.application.eager_load! unless Rails.env.production?
      ActiveRecord::Base.descendants.select { |model| model.include?(included_module) }
    end

    def self.type_names
      included_in_models.map { |model| model.base_class.name }.uniq
    end
  end
end
