# frozen_string_literal: true

module BetterTogether
  # One volume and its issues.
  class PublicationVolumesController < ApplicationController
    include PublicationPages

    def show
      publication = publication_by(params[:publication_id])
      @volume = visible_or_not_found(publication&.volumes&.find_by(number: params[:number])) || return
      @publication = publication
      @issues = policy_scope(BetterTogether::PublicationIssue)
                .where(publication_volume_id: @volume.id).reorder(number: :asc).to_a
    end
  end
end
