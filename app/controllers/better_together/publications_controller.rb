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
                 .where(publication_id: @publication.id).reorder(number: :desc)
                 .includes(cover_image_attachment: :blob).to_a
      @issues = policy_scope(BetterTogether::PublicationIssue)
                .where(publication_volume_id: @volumes.map(&:id)).reorder(number: :asc)
                .includes(cover_image_attachment: :blob)
                .group_by(&:publication_volume_id)
    end

    def new
      @publication = BetterTogether::Publication.new(privacy: 'private')
      authorize @publication
      @communities = publishing_communities
    end

    def create
      @publication = BetterTogether::Publication.new(publication_params(on_create: true))
      @publication.community = publishing_communities.find { |community| community.id == @publication.community_id }
      authorize @publication
      return redirect_to_saved(created: true) if @publication.save

      @communities = publishing_communities
      render :new, status: :unprocessable_entity
    end

    def edit
      @publication = manageable_or_not_found(publication_by(params[:id]), :update?) || return
    end

    def update
      @publication = manageable_or_not_found(publication_by(params[:id]), :update?) || return
      return redirect_to_saved(created: false) if @publication.update(keep_published_time(publication_params, @publication))

      render :edit, status: :unprocessable_entity
    end

    def destroy
      publication = manageable_or_not_found(publication_by(params[:id]), :destroy?) || return
      destroy_and_return(publication, publications_path(locale: I18n.locale))
    end

    private

    # Communities on this platform whose publications the person may create.
    def publishing_communities
      @publishing_communities ||=
        BetterTogether::Community.where(platform_id: Current.platform&.id).includes(:string_translations)
                                 .select { |community| policy(BetterTogether::Publication.new(community:)).create? }
    end

    def publication_params(on_create: false)
      permitted = BetterTogether::Publication.permitted_attributes(destroy: true)
      permitted -= [:community_id] unless on_create
      params.require(:publication).permit(permitted)
    end

    def redirect_to_saved(created:)
      redirect_to publication_path(@publication.identifier, locale: I18n.locale),
                  notice: saved_notice(@publication, created:), status: :see_other
    end
  end
end
