# frozen_string_literal: true

# Gives every platform that already has roles the default office roles of a governing body. The roles carry no
# permissions. Idempotent; an existing role keeps its name and description.
class SeedGoverningBodyOfficeRoles < ActiveRecord::Migration[7.2]
  RESOURCE_TYPE = 'BetterTogether::GoverningBody'

  def up
    return unless tables_ready?

    BetterTogether::Role.reset_column_information
    BetterTogether::Role.where.not(platform_id: nil).distinct.pluck(:platform_id).each do |platform_id|
      definitions.each { |definition| plant(definition, platform_id) }
    end
  end

  def down; end

  private

  def tables_ready?
    table_exists?(:better_together_roles) && column_exists?(:better_together_roles, :platform_id)
  end

  def definitions
    path = BetterTogether::Engine.root.join('config/seeds/better_together/rbac/records/roles.yml')
    YAML.load_file(path).fetch('records').select { |record| record.dig('attributes', 'resource_type') == RESOURCE_TYPE }
  end

  def plant(definition, platform_id)
    BetterTogether::GoverningBody.name # loads the class, which registers its resource type
    return if BetterTogether::Role.exists?(identifier: definition['key'], platform_id:)

    role = BetterTogether::Role.new(identifier: definition['key'], platform_id:, resource_type: RESOURCE_TYPE,
                                    protected: true, position: definition['position'])
    # A host may enable only some of the packet's locales.
    definition['translations'].slice(*I18n.available_locales.map(&:to_s)).each do |locale, values|
      Mobility.with_locale(locale) { role.assign_attributes(values) }
    end
    role.save!
  end
end
