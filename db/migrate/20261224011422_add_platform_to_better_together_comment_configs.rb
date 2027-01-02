# frozen_string_literal: true

# Gives reply settings a platform, taken from the record they belong to. Idempotent.
class AddPlatformToBetterTogetherCommentConfigs < ActiveRecord::Migration[7.2]
  def up
    return unless table_exists?(:better_together_comment_configs)

    unless column_exists?(:better_together_comment_configs, :platform_id)
      add_reference :better_together_comment_configs, :platform, type: :uuid,
                                                                 index: { name: 'bt_comment_configs_on_platform' }
    end
    unless foreign_key_exists?(:better_together_comment_configs, :better_together_platforms)
      add_foreign_key :better_together_comment_configs, :better_together_platforms, column: :platform_id
    end
    backfill_platforms
  end

  def down
    return unless column_exists?(:better_together_comment_configs, :platform_id)

    remove_reference :better_together_comment_configs, :platform,
                     foreign_key: { to_table: :better_together_platforms },
                     index: { name: 'bt_comment_configs_on_platform' }
  end

  private

  def backfill_platforms
    BetterTogether::CommentConfig.reset_column_information
    configs = BetterTogether::CommentConfig.unscoped.where(platform_id: nil)
    fallback = BetterTogether::Platform.where(host: true).pick(:id)
    configs.find_each do |config|
      owner = config.commentable
      owner = owner.try(:event) unless owner.respond_to?(:platform_id)
      platform_id = owner.try(:platform_id) || fallback
      config.update_columns(platform_id:) if platform_id # rubocop:disable Rails/SkipsModelValidations
    end
  end
end
