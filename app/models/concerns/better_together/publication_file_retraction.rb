# frozen_string_literal: true

module BetterTogether
  # When an issue stops being open to everyone, its public file stops being public too,
  # unless another open issue uses it. Covers the issue and its publication, by any route.
  module PublicationFileRetraction
    extend ActiveSupport::Concern

    included do
      # prepend: read what is open before dependent records are destroyed.
      before_update :remember_open_files
      before_destroy :remember_open_files, prepend: true
      after_commit :retract_closed_files, on: %i[update destroy]
    end

    private

    def remember_open_files
      @open_file_ids = open_issues.where.not(upload_id: nil).pluck(:upload_id)
    end

    def retract_closed_files
      ids = Array(@open_file_ids) - BetterTogether::PublicationIssue.open_to_everyone.pluck(:upload_id)
      BetterTogether::Upload.where(id: ids, privacy: 'public').find_each { |upload| upload.update(privacy: 'private') }
      @open_file_ids = nil
    end
  end
end
