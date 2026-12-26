# frozen_string_literal: true

# Adds the manage_governance permission and the records keeper role that holds it to every platform that already
# has governing body roles. Idempotent.
class SeedManageGovernancePermission < ActiveRecord::Migration[7.2]
  PERMISSION = 'manage_governance'
  ROLE = 'governing_body_records_keeper'
  RESOURCE_TYPE = 'BetterTogether::GoverningBody'

  def up
    return unless table_exists?(:better_together_roles) && column_exists?(:better_together_roles, :platform_id)

    [BetterTogether::Role, BetterTogether::ResourcePermission].each(&:reset_column_information)
    BetterTogether::Role.where(resource_type: RESOURCE_TYPE).distinct.pluck(:platform_id).compact.each do |platform_id|
      grant(role(platform_id), permission(platform_id), platform_id)
    end
  end

  def down; end

  private

  def grant(role, permission, platform_id)
    return if BetterTogether::RoleResourcePermission.exists?(role_id: role.id, resource_permission_id: permission.id)

    BetterTogether::RoleResourcePermission.create!(role_id: role.id, resource_permission_id: permission.id, platform_id:)
  end

  def permission(platform_id)
    record = BetterTogether::ResourcePermission.find_or_initialize_by(identifier: PERMISSION, platform_id:)
    return record if record.persisted?

    scope = BetterTogether::ResourcePermission.where(platform_id:, resource_type: 'BetterTogether::Community')
    record.assign_attributes(action: 'manage', target: 'governance', resource_type: 'BetterTogether::Community',
                             protected: true, position: scope.maximum(:position).to_i + 1)
    record.save!
    record
  end

  def role(platform_id)
    record = BetterTogether::Role.find_by(identifier: ROLE, platform_id:)
    return record if record

    record = BetterTogether::Role.new(identifier: ROLE, platform_id:, resource_type: RESOURCE_TYPE, protected: true,
                                      position: next_role_position(platform_id))
    definition['translations'].slice(*I18n.available_locales.map(&:to_s)).each do |locale, values|
      Mobility.with_locale(locale) { record.assign_attributes(values) }
    end
    record.save!
    record
  end

  def next_role_position(platform_id)
    BetterTogether::Role.where(platform_id:, resource_type: RESOURCE_TYPE).maximum(:position).to_i + 1
  end

  def definition
    path = BetterTogether::Engine.root.join('config/seeds/better_together/rbac/records/roles.yml')
    YAML.load_file(path).fetch('records').find { |record| record['key'] == ROLE }
  end
end
