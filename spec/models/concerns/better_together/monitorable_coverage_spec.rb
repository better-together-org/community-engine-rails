# frozen_string_literal: true

require 'rails_helper'

# Everything a member can be reported for writing is monitored, or says why not.
RSpec.describe BetterTogether::Monitorable do
  # Columns that hold choices, addresses and keys rather than a member's words.
  def self.system_names
    exact = %w[type privacy identifier status source slug locale timezone time_zone category kind state urgency layout
               template]
    endings = %w[type id url uri key token digest state status at zone color checksum algorithm ref source policy mode
                 rule visibility]
    /\A(#{exact.join('|')})\z|_(#{endings.join('|')})\z/
  end

  def column_names(model)
    model.columns.select { |column| %i[string text].include?(column.type) && !column.array }.map(&:name)
  end

  def rich_text_names(model)
    model.reflect_on_all_associations(:has_one).map { |association| association.name.to_s }
         .grep(/\Arich_text_/).map { |name| name.delete_prefix('rich_text_') }
  end

  # Each translated attribute also answers per language, as description_en.
  def text_attributes(model)
    names = column_names(model) | model.try(:mobility_attributes).to_a.map(&:to_s) | rich_text_names(model)
    names.map { |name| name.sub(/_(#{I18n.available_locales.join('|')})\z/, '') }.uniq
  end

  BetterTogether::Reportable.included_in_models.each do |model|
    it "covers every text attribute of #{model.name}", :aggregate_failures do
      expect(model).to include(described_class)

      monitored = model.monitored_attributes.map(&:to_s)
      unexplained = text_attributes(model).grep_v(self.class.system_names) - monitored - model.monitoring_exemptions.keys
      expect(unexplained).to be_empty, "#{model.name} has unmonitored text: #{unexplained.join(', ')}"
    end
  end
end
