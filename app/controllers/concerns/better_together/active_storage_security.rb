# frozen_string_literal: true

module BetterTogether
  # Gates ActiveStorage blob/representation proxy routes through the CE auth model.
  #
  # Included into ActiveStorage proxy and redirect controllers via the
  # active_storage_security initializer. Runs after ActiveStorage::SetBlob sets @blob.
  #
  # Gate logic (fail-closed):
  #   0. The blob's actual byte content must match its declared content_type (see
  #      #verify_content_signature) -- runs first, before any auth/privacy check, and
  #      before any representation/variant generation is ever attempted.
  #   1. Blob not attached to any record → require authentication (no orphaned public blobs).
  #   1a. If the attachment record is an ActionText::RichText (an inline Trix/rich-text image
  #       embed -- e.g. Page#content, Post#content, Content::Hero#content -- attaches to that
  #       join row, not the field's owning record), resolve through to record.record first, so
  #       every check below reflects the record a viewer actually sees, not the storage-only
  #       join row (which never responds to privacy_public? and has no Pundit policy).
  #   2. Blob is attached to a publicly-accessible record → allow unauthenticated.
  #      "Publicly accessible" = Privacy#privacy_public? for most records; for a
  #      Content::Block it is BlockPolicy#show? as an anonymous viewer (so a public
  #      block on an unpublished/private page is not served); for a Sitemap it is
  #      "platform is locally-hosted and public" (Sitemap has no creator/owner, so it
  #      doesn't carry Privacy -- see SitemapsController#indexable_platform?).
  #   3. Otherwise require the user to be signed in.
  #   4. If the attachment record has a Pundit policy responding to #download? → enforce it
  #      (Content::BlockPolicy#download? aliases #show?).
  #
  # Handles signed blob IDs and signed blob/variation IDs (representations).
  # @blob is set by ActiveStorage::SetBlob or ActiveStorage::SetBlobAndVariation before
  # this filter runs because before_actions added via `include` append to the chain.
  module ActiveStorageSecurity
    extend ActiveSupport::Concern
    include BetterTogether::PersonMediaRules

    # Bytes needed for Marcel to reliably sniff a magic-byte signature. Every format this
    # app accepts (images, PDFs, common documents) resolves from well under this window --
    # avoids downloading a potentially large file just to check its header.
    CONTENT_SIGNATURE_SNIFF_BYTES = 4096

    included do
      before_action :verify_content_signature
      before_action :authorize_blob_access
      after_action :apply_media_cache_headers
    end

    private

    # ActiveStorage::DirectUploadsController#create only ever receives metadata (filename,
    # byte_size, checksum, declared content_type) -- the browser uploads bytes straight to
    # the storage service via a presigned URL, bypassing Rails entirely, so there is nothing
    # to inspect at creation time. This is the earliest point real bytes exist to check
    # against what was declared, and it runs before representation/variant generation ever
    # invokes libvips -- making explicit and universal what libvips' own untrusted-loader
    # denylist otherwise only does implicitly, and only for the specific loaders it happens
    # to block.
    def verify_content_signature
      return unless @blob.present?

      sniffed_type = sniff_content_type(@blob)
      return if sniffed_type.nil? # sniffing failed open -- don't block on our own I/O error
      return if sniffed_type == @blob.content_type

      Rails.logger.warn(
        '[BetterTogether::ActiveStorageSecurity] content signature mismatch for blob ' \
        "#{@blob.id}: declared #{@blob.content_type.inspect}, sniffed #{sniffed_type.inspect}"
      )
      head :unprocessable_entity
    end

    # Deliberately uses Marcel::Magic.by_magic directly, not the higher-level
    # Marcel::MimeType.for -- that convenience method also blends in the filename and
    # declared_type as fallback signals when magic-byte detection is inconclusive, which
    # would let an attacker's own filename/content-type claim influence the very check
    # meant to catch a mismatch between the two. Pure byte-content detection only; nil
    # (unrecognized magic signature) is handled by the caller as fail-open, not a mismatch.
    def sniff_content_type(blob)
      chunk = blob.download_chunk(0...CONTENT_SIGNATURE_SNIFF_BYTES)
      Marcel::Magic.by_magic(StringIO.new(chunk))&.type
    rescue StandardError => e
      Rails.logger.warn(
        "[BetterTogether::ActiveStorageSecurity] content signature sniff failed for blob #{blob.id}: #{e.class}: #{e.message}"
      )
      # Failing open is deliberate, but a storage backend that always fails the
      # read silently disables this check, so surface it to error reporting.
      BetterTogether.report_error(e, context: { blob_id: blob.id, check: 'content_signature_sniff' })
      nil
    end

    def authorize_blob_access
      return unless @blob.present?
      return head :not_found unless blob_belongs_to_current_platform?

      record = authorizable_record_for(@blob)
      return if performed?

      return if publicly_accessible?(record)

      unless user_signed_in?
        head :unauthorized
        return
      end

      enforce_download_policy!(record) if record
    end

    # Resolves the record a viewer is really reading. A lookup error must not turn into "no record",
    # because no record means any signed-in viewer passes; fail closed instead.
    def authorizable_record_for(blob)
      resolve_authorizable_record(attachment_record_for(blob))
    rescue StandardError => e
      Rails.logger.warn("[BetterTogether::ActiveStorageSecurity] record lookup failed for blob #{blob.id}: #{e.class}")
      BetterTogether.report_error(e, context: { blob_id: blob.id, check: 'blob_record_lookup' })
      head :forbidden
      nil
    end

    # A blob stored on one platform's own service is served only on that platform, so a shared
    # URL or a mirrored attachment cannot expose it elsewhere. Default-service blobs are unaffected.
    def blob_belongs_to_current_platform?
      owner_id = BetterTogether::Storage::TenantService.owner_platform_id(@blob.service_name)
      owner_id.nil? || ::Current.platform.nil? || owner_id == ::Current.platform.id
    end

    # Returns the first attachment's record, or nil when the blob has no attachment.
    # A blob may be attached to many records (e.g. via mirror/shared uploads);
    # we check the first one. All attachments of a shared blob should have the
    # same privacy model in practice.
    def attachment_record_for(blob)
      blob.attachments.first&.record
    end

    # An inline Trix/rich-text image embed attaches to the ActionText::RichText join
    # row, not the field's owning record (Mobility's action_text backend just calls
    # Rails' own has_rich_text under the hood). Resolve through to that true owner once,
    # up front, so both the privacy check and the download-policy check below see the
    # record a viewer actually reads (Page, Post, Content::Hero, ...) instead of a join
    # row that never responds to privacy_public? and has no Pundit policy of its own --
    # which would otherwise both 401 anonymous visitors unconditionally and silently
    # wave through any signed-in user regardless of the real record's privacy.
    def resolve_authorizable_record(record)
      BetterTogether::ActiveStorageAttachmentRecord.resolve(record)
    end

    def publicly_accessible?(record)
      return sitemap_publicly_accessible?(record) if record.is_a?(BetterTogether::Sitemap)
      return true if always_shown?(record)
      return false unless record.respond_to?(:privacy_public?)

      # A content block is bounded by its page: a public block whose page is
      # unpublished/private is not anonymously accessible. Delegate to the block
      # policy (evaluated as an anonymous viewer) so markup and media agree.
      return BetterTogether::Content::BlockPolicy.new(nil, record).show? if record.is_a?(BetterTogether::Content::Block)

      # Drafts and children of a hidden publication keep a public privacy value, so ask the policy.
      return Pundit.policy(nil, record).show? if record.is_a?(BetterTogether::PublicationPlatformConsistency)

      record.respond_to?(:effective_privacy_public?) ? record.effective_privacy_public? : record.privacy_public?
    end

    # The host platform and host community are the site's brand (logo, cover, profile image). They must
    # render for anonymous visitors whatever the platform's privacy, or a private platform's sign-in and
    # registration pages lose their logo.
    def host_brand_asset?(record)
      (record.is_a?(BetterTogether::Platform) || record.is_a?(BetterTogether::Community)) && record.host?
    end

    # Sitemap is a system-generated infra artifact with no creator/owner -- not user
    # content -- so it doesn't carry the Privacy concern. Mirrors
    # SitemapsController#indexable_platform? instead of forcing it through
    # PublicVisibilityGate/Creatable semantics that don't fit a record nobody authored.
    def sitemap_publicly_accessible?(sitemap)
      platform = sitemap.platform
      platform.respond_to?(:local_hosted?) && platform.local_hosted? && platform.privacy_public?
    rescue StandardError
      false
    end

    def apply_media_cache_headers
      return unless @blob.present?

      policy = media_cache_policy_for_blob
      response.set_header('X-BTS-Cache-Scope', revalidate_person_media? ? 'private' : policy.cache_scope)

      return if policy.public?

      response.headers['Cache-Control'] = BetterTogether::MediaCachePolicy::PRIVATE_CACHE_CONTROL
    end

    def media_cache_policy_for_blob
      BetterTogether::MediaCachePolicy.for_blob(@blob)
    end

    # Runs the record's Pundit policy #download? check, or #show? when the policy defines no
    # download?, so a viewer who may not see a record cannot fetch its media. A record with no
    # policy at all is left to the controller that owns that resource type.
    def enforce_download_policy!(record, attachment_name = @blob.try(:attachments)&.first&.name)
      policy = Pundit.policy(current_user, record)
      return if download_allowed?(policy, attachment_name)

      head :forbidden
    rescue Pundit::NotAuthorizedError
      head :forbidden
    end

    # Asks the policy, per attachment if it can; allows only when it defines no check at all.
    def download_allowed?(policy, attachment_name)
      return policy.download_attachment?(attachment_name) if policy.class.method_defined?(:download_attachment?)

      action = %i[download? show?].find { |name| policy.respond_to?(name) }
      action.nil? || policy.public_send(action)
    end
  end
end
