# frozen_string_literal: true

module BetterTogether
  # One issue: its file in the reader and its contents.
  class PublicationIssuesController < ApplicationController
    include PublicationPages

    def show
      @publication = publication_by(params[:publication_id])
      @volume = @publication&.volumes&.find_by(number: params[:volume_number])
      @issue = visible_or_not_found(@volume&.issues&.find_by(number: params[:number])) || return
      @articles = listed_articles
    end

    private

    def listed_articles
      policy_scope(BetterTogether::PublicationArticle)
        .where(publication_issue_id: @issue.id)
        .reorder(position: :asc, start_page: :asc)
        .includes(:string_translations, contributions: :author)
    end
  end
end
