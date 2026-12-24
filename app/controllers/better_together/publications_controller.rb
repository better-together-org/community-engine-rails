# frozen_string_literal: true

module BetterTogether
  # Public list of publications, and one publication with its volumes and issues.
  class PublicationsController < ApplicationController
    include PublicationPages

    def index
      authorize BetterTogether::Publication
      @publications = policy_scope(BetterTogether::Publication)
                      .includes(:string_translations, cover_image_attachment: :blob)
                      .to_a.sort_by { |publication| publication.title.to_s.downcase }
    end

    def show
      @publication = visible_or_not_found(publication_by(params[:id])) || return
      @volumes = policy_scope(BetterTogether::PublicationVolume)
                 .where(publication_id: @publication.id).reorder(number: :desc).to_a
      @issues = policy_scope(BetterTogether::PublicationIssue)
                .where(publication_volume_id: @volumes.map(&:id)).reorder(number: :asc)
                .group_by(&:publication_volume_id)
    end
  end
end
