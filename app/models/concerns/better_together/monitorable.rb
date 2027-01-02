# frozen_string_literal: true

module BetterTogether
  # Text a member writes that a platform's monitoring checks when it is saved. Includers name the
  # attributes with `monitors`, and give a reason for any text attribute they leave out.
  module Monitorable
    extend ActiveSupport::Concern

    included do
      class_attribute :monitored_attributes, instance_writer: false, default: []
      class_attribute :monitoring_exemptions, instance_writer: false, default: {}

      # Inside the transaction, so a hold exists before anything that runs after commit can
      # announce the record.
      after_save :check_monitored_text
    end

    class_methods do
      def monitors(*names)
        self.monitored_attributes = (monitored_attributes + names).uniq
      end

      def monitoring_exempt(reasons)
        self.monitoring_exemptions = monitoring_exemptions.merge(reasons.stringify_keys)
      end
    end

    def self.included_in_models
      included_module = self
      Rails.application.eager_load! unless Rails.env.production?
      ActiveRecord::Base.descendants.select { |model| model.include?(included_module) }
    end

    # Every language's words, with the address of each link, as one text.
    def monitored_text
      I18n.available_locales.flat_map do |locale|
        Mobility.with_locale(locale) { self.class.monitored_attributes.map { |name| monitored_words(public_send(name)) } }
      end.compact_blank.uniq.join("\n")
    end

    # Who wrote it, for the posting rate.
    def monitored_writer_column
      %w[creator_id sender_id].find { |column| self.class.column_names.include?(column) }
    end

    private

    def monitored_words(value)
      return value.to_s unless value.respond_to?(:body)

      body = value.body
      return unless body

      links = body.to_html.scan(/href="([^"]+)"/).flatten
      [body.to_plain_text, *links].join("\n")
    end

    def check_monitored_text
      BetterTogether::ContentMonitoring.check(self) if monitored_save?
    end

    # A pin, a preference or another unrelated change neither loads every language nor holds what is already on view.
    def monitored_save?
      previously_new_record? ||
        saved_changes.keys.intersect?(monitored_attributes.map(&:to_s) + %w[privacy published_at]) ||
        monitored_rows_changed?
    end

    # Translated and formatted text is kept in associated rows.
    def monitored_rows_changed?
      self.class.reflect_on_all_associations.map(&:name).grep(/translations\z|\Arich_text_/).any? do |name|
        Array(association(name).target).any? { |row| row.changed? || row.saved_changes? }
      end
    end
  end
end
