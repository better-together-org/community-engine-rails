# frozen_string_literal: true

# Where a sign-in client may ask for a person to be sent after signing out of this platform.
class AddPostLogoutRedirectUrisToBetterTogetherOauthApplications < ActiveRecord::Migration[7.2]
  def change
    return unless table_exists?(:better_together_oauth_applications)
    return if column_exists?(:better_together_oauth_applications, :post_logout_redirect_uris)

    add_column :better_together_oauth_applications, :post_logout_redirect_uris, :text
  end
end
