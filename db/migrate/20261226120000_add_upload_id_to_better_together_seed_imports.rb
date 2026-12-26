# frozen_string_literal: true

# The open multipart upload of a packet that goes straight from the browser to object storage.
class AddUploadIdToBetterTogetherSeedImports < ActiveRecord::Migration[7.1]
  def up
    return if column_exists?(:better_together_seed_imports, :upload_id)

    add_column :better_together_seed_imports, :upload_id, :string
  end

  def down
    remove_column :better_together_seed_imports, :upload_id if column_exists?(:better_together_seed_imports, :upload_id)
  end
end
