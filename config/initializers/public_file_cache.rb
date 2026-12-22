# frozen_string_literal: true

# A deleted file leaves no cached copy behind on this server.
ActiveSupport.on_load(:active_storage_blob) do
  after_destroy_commit { BetterTogether::PublicFileCache.default.delete(key) }
end
