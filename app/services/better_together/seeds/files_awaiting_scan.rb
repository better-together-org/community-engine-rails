# frozen_string_literal: true

module BetterTogether
  module Seeds
    # The files on one platform that are attached to something but that nobody can open yet, newest first,
    # as blob id => :pending, :held or :blocked. The copy of each planted seed kept for the record is left out.
    module FilesAwaitingScan
      RELEASED = %w[clean override_released].freeze
      BLOCKED = %w[quarantined blocked].freeze

      module_function

      def call(platform)
        scanned(platform).merge(embedded(platform))
      end

      # A file shared by several records opens once any of them has a clean result.
      def scanned(platform)
        items = items_for(platform)
        held = items.where.not(lifecycle_state: RELEASED)
                    .where.not(blob_id: items.where(lifecycle_state: RELEASED).select(:blob_id))
        held.order(created_at: :desc).pluck(:blob_id, :lifecycle_state)
            .to_h { |id, state| [id, state == 'pending_scan' ? :pending : kind(state)] }
      end

      # Images and files placed inside rich text are shown from their own review record, which a scan
      # result does not release.
      def embedded(platform)
        subjects = BetterTogether::ContentSecurity::Subject
        embeds = subjects.for_platform(platform)
                         .where(subjects.arel_table[:attachment_name].matches('%:embed:%'))
                         .where.not(aggregate_verdict: subjects::RELEASED_VERDICTS)
                         .where(active_storage_blob_id: ActiveStorage::Attachment.select(:blob_id))
        embeds.pluck(:active_storage_blob_id, :aggregate_verdict).to_h { |id, verdict| [id, kind(verdict)] }
      end

      # Only records whose file is still attached: a replaced or removed one is no longer waiting for anything.
      def items_for(platform)
        BetterTogether::ContentSecurity::Item.for_platform(platform)
                                             .where.not(attachable_type: BetterTogether::Seed.polymorphic_name)
                                             .where(blob_id: ActiveStorage::Attachment.select(:blob_id))
      end

      def kind(state)
        BLOCKED.include?(state) ? :blocked : :held
      end
    end
  end
end
