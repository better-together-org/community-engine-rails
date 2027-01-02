# frozen_string_literal: true

module BetterTogether
  # The volumes or issues either side of one, among those the visitor may see.
  module PublicationNeighbours
    extend ActiveSupport::Concern

    private

    def neighbouring_volumes(volume)
      volumes = policy_scope(BetterTogether::PublicationVolume)
                .where(publication_id: volume.publication_id).reorder(number: :asc).to_a
      either_side(volumes, volumes.index { |other| other.id == volume.id })
    end

    # Follows the publication across volume boundaries.
    def neighbouring_issues(issue)
      rows = ordered_issue_ids(issue.volume.publication_id)
      ids = either_side(rows, rows.index(issue.id))
      found = BetterTogether::PublicationIssue.where(id: ids.compact).includes(volume: :publication).index_by(&:id)
      ids.map { |id| found[id] }
    end

    def ordered_issue_ids(publication_id)
      numbers = BetterTogether::PublicationVolume.where(publication_id:).pluck(:id, :number).to_h
      policy_scope(BetterTogether::PublicationIssue)
        .where(publication_volume_id: numbers.keys).pluck(:id, :publication_volume_id, :number)
        .sort_by { |_id, volume_id, number| [numbers[volume_id], number] }.map(&:first)
    end

    def either_side(list, index)
      return [nil, nil] unless index

      [index.positive? ? list[index - 1] : nil, list[index + 1]]
    end
  end
end
