# frozen_string_literal: true

# Adds the two broadcast permissions to every platform that has roles. send_platform_broadcasts goes to
# the platform manager and platform steward roles; send_community_broadcasts to the community organizer
# role. Idempotent.
class SeedBroadcastPermissions < ActiveRecord::Migration[7.2]
  PLATFORM = { identifier: 'send_platform_broadcasts', target: 'platform_broadcasts',
               resource_type: 'BetterTogether::Platform', position: 30 }.freeze
  COMMUNITY = { identifier: 'send_community_broadcasts', target: 'community_broadcasts',
                resource_type: 'BetterTogether::Community', position: 15 }.freeze

  def up
    return unless tables_ready?

    models.each(&:reset_column_information)
    platform_ids.each do |platform_id|
      grant(platform_id, PLATFORM, role_ids(platform_id, %w[platform_manager platform_steward]))
      grant(platform_id, COMMUNITY, role_ids(platform_id, %w[community_organizer]))
    end
  end

  def down
    return unless tables_ready?

    ids = BetterTogether::ResourcePermission.where(identifier: [PLATFORM[:identifier], COMMUNITY[:identifier]])
                                            .pluck(:id)
    BetterTogether::RoleResourcePermission.where(resource_permission_id: ids).delete_all
    # Protected rows refuse #destroy, so delete them and their slug history directly.
    if table_exists?(:friendly_id_slugs)
      FriendlyId::Slug.where(sluggable_type: 'BetterTogether::ResourcePermission', sluggable_id: ids).delete_all
    end
    BetterTogether::ResourcePermission.where(id: ids).delete_all
  end

  private

  def models
    [BetterTogether::ResourcePermission, BetterTogether::Role, BetterTogether::RoleResourcePermission]
  end

  def tables_ready?
    %i[better_together_resource_permissions better_together_roles better_together_role_resource_permissions]
      .all? { |table| table_exists?(table) && column_exists?(table, :platform_id) }
  end

  def platform_ids
    BetterTogether::Role.where.not(platform_id: nil).distinct.pluck(:platform_id)
  end

  def role_ids(platform_id, identifiers)
    BetterTogether::Role.where(platform_id:, identifier: identifiers).pluck(:id)
  end

  def grant(platform_id, attributes, role_ids)
    permission = find_or_create_permission(platform_id, attributes)
    role_ids.each do |role_id|
      next if BetterTogether::RoleResourcePermission.exists?(role_id:, resource_permission_id: permission.id)

      BetterTogether::RoleResourcePermission.create!(role_id:, resource_permission_id: permission.id, platform_id:)
    end
  end

  def find_or_create_permission(platform_id, attributes)
    permission = BetterTogether::ResourcePermission.find_or_initialize_by(identifier: attributes[:identifier],
                                                                          platform_id:)
    return permission if permission.persisted?

    permission.assign_attributes(action: 'manage', target: attributes[:target], protected: true,
                                 resource_type: attributes[:resource_type],
                                 position: free_position(platform_id, attributes))
    permission.save!(validate: false)
    permission
  end

  def free_position(platform_id, attributes)
    scope = BetterTogether::ResourcePermission.where(platform_id:, resource_type: attributes[:resource_type])
    return attributes[:position] unless scope.exists?(position: attributes[:position])

    scope.maximum(:position).to_i + 1
  end
end
