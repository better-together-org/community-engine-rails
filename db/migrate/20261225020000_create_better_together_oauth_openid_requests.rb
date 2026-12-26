# frozen_string_literal: true

# Holds the OpenID Connect nonce of an authorization code until it is exchanged.
class CreateBetterTogetherOauthOpenidRequests < ActiveRecord::Migration[7.2]
  def up
    return if table_exists?(:better_together_oauth_openid_requests)

    create_bt_table :oauth_openid_requests do |t|
      t.bt_references :access_grant, null: false, index: { name: 'idx_bt_oauth_openid_requests_grant' },
                                     target_table: :better_together_oauth_access_grants,
                                     foreign_key: { to_table: :better_together_oauth_access_grants, on_delete: :cascade }
      t.string :nonce, null: false
    end
  end

  def down
    drop_table :better_together_oauth_openid_requests if table_exists?(:better_together_oauth_openid_requests)
  end
end
