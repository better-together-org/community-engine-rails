# frozen_string_literal: true

module BetterTogether
  # One volume and its issues, and the forms that manage volumes.
  class PublicationVolumesController < ApplicationController
    include PublicationPages
    include PublicationNeighbours

    helper BetterTogether::PdfReaderHelper

    def show
      @volume = visible_or_not_found(find_volume) || return
      @issues = issues_of(policy_scope(BetterTogether::PublicationIssue))
      load_articles
      @previous_volume, @next_volume = neighbouring_volumes(@volume)
    end

    def new
      @publication = manageable_or_not_found(publication_by(params[:publication_id]), :update?) || return
      @volume = @publication.volumes.build(number: @publication.volumes.maximum(:number).to_i + 1,
                                           year: Date.current.year)
      authorize @volume
    end

    def create
      @publication = manageable_or_not_found(publication_by(params[:publication_id]), :update?) || return
      @volume = @publication.volumes.build(volume_params)
      authorize @volume
      return redirect_to_saved(created: true) if @volume.save

      render :new, status: :unprocessable_entity
    end

    def edit
      @volume = manageable_or_not_found(find_volume, :update?) || return
    end

    def update
      @volume = manageable_or_not_found(find_volume, :update?) || return
      return redirect_to_saved(created: false) if @volume.update(volume_params)

      render :edit, status: :unprocessable_entity
    end

    def destroy
      volume = manageable_or_not_found(find_volume, :destroy?) || return
      destroy_and_return(volume, publication_path(@publication.identifier, locale: I18n.locale))
    end

    private

    def issues_of(scope)
      issues = scope.where(publication_volume_id: @volume.id).reorder(number: :asc)
                    .includes(:string_translations, :platform, { contributions: :author },
                              { upload: { file_attachment: :blob } }, cover_image_attachment: :blob).to_a
      share_parent(issues, :volume, @volume)
      issues
    end

    def load_articles
      articles = listed_articles.to_a
      share_parent(articles, :issue, @issues)
      preload_bylines(@issues + articles)
      @articles = articles.group_by(&:publication_issue_id)
    end

    def listed_articles
      policy_scope(BetterTogether::PublicationArticle)
        .where(publication_issue_id: @issues.map(&:id))
        .reorder(position: :asc, start_page: :asc)
        .includes(:string_translations, :platform, contributions: :author)
    end

    def find_volume
      @publication = publication_by(params[:publication_id])
      @publication&.volumes&.find_by(number: params[:number])
    end

    def volume_params
      permitted = BetterTogether::PublicationVolume.permitted_attributes(destroy: true) - [:publication_id]
      params.require(:publication_volume).permit(permitted)
    end

    def redirect_to_saved(created:)
      redirect_to publication_volume_path(@publication.identifier, @volume.number, locale: I18n.locale),
                  notice: saved_notice(@volume, created:), status: :see_other
    end
  end
end
