# frozen_string_literal: true

module BetterTogether
  # When an issue stops being open to everyone, its public file stops being public too, unless another
  # open issue or a publicly visible block offers it. Covers the issue and its publication, by any route.
  module PublicationFileRetraction
    extend ActiveSupport::Concern

    included do
      # prepend: read what is open before dependent records are destroyed.
      before_update :remember_open_files
      before_destroy :remember_open_files, prepend: true
      after_commit :retract_closed_files, on: %i[update destroy]
    end

    FILE_BLOCKS = %w[BetterTogether::Content::FileDownloadBlock BetterTogether::Content::PdfReaderBlock].freeze

    private

    def remember_open_files
      # Added to, not replaced: a transaction may save the record more than once.
      @open_file_ids = Array(@open_file_ids) | open_issues.where.not(upload_id: nil).pluck(:upload_id)
    end

    def retract_closed_files
      ids = Array(@open_file_ids) - BetterTogether::PublicationIssue.open_to_everyone.pluck(:upload_id)
      ids -= offered_by_public_blocks(ids) if ids.any?
      BetterTogether::Upload.where(id: ids, privacy: 'public').find_each { |upload| make_private(upload) }
      @open_file_ids = nil
    end

    # Files a signed-out visitor can already open from a block, placed there on purpose.
    def offered_by_public_blocks(ids)
      blocks = BetterTogether::Content::Block.arel_table
      upload_id = Arel::Nodes::InfixOperation.new('->>', blocks[:content_data], Arel::Nodes.build_quoted('upload_id'))
      BetterTogether::Content::Block.where(type: FILE_BLOCKS).where(upload_id.in(ids.map(&:to_s)))
                                    .select { |block| BetterTogether::Content::BlockPolicy.new(nil, block).show? }
                                    .map(&:upload_id)
    end

    # An upload that no longer validates must not stay public because of it.
    def make_private(upload)
      return if upload.update(privacy: 'private')

      Rails.logger.warn("Upload #{upload.id} made private despite errors: #{upload.errors.full_messages.to_sentence}")
      upload.update_columns(privacy: 'private')
    end
  end
end
