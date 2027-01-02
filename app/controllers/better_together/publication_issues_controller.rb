# frozen_string_literal: true

module BetterTogether
  # One issue: its file in the reader and its contents, and the form that manages both.
  class PublicationIssuesController < ApplicationController
    include PublicationPages
    include PublicationIssueFile
    include PublicationNeighbours
    include PublicationIssuePageFiles

    def show
      @issue = visible_or_not_found(find_issue) || return
      @articles = listed_articles.to_a
      share_parent(@articles, :issue, @issue)
      load_contributors
      @previous_issue, @next_issue = neighbouring_issues(@issue)
      @shareable = BetterTogether::PublicationIssuePolicy.new(nil, @issue).show?
    end

    def new
      return unless find_manageable_volume

      @issue = @volume.issues.build(number: @volume.issues.maximum(:number).to_i + 1, privacy: 'private')
      authorize @issue
    end

    def create
      return unless find_manageable_volume

      @issue = @volume.issues.build
      @issue.assign_attributes(issue_params)
      authorize @issue
      return redirect_to_saved(created: true) if save_issue

      render :new, status: :unprocessable_entity
    end

    def edit
      @issue = manageable_or_not_found(find_issue, :update?) || return
    end

    def update
      @issue = manageable_or_not_found(find_issue, :update?) || return
      @issue.assign_attributes(keep_published_time(issue_params, @issue))
      return redirect_to_saved(created: false) if save_issue

      render :edit, status: :unprocessable_entity
    end

    def destroy
      issue = manageable_or_not_found(find_issue, :destroy?) || return
      destroy_and_return(issue, publication_path(@publication.identifier, locale: I18n.locale))
    end

    private

    def find_volume
      @publication = publication_by(params[:publication_id])
      @volume = @publication&.volumes&.find_by(number: params[:volume_number])
    end

    def find_manageable_volume
      manageable_or_not_found(find_volume, :update?)
    end

    def find_issue
      find_volume&.issues&.find_by(number: params[:number])
    end

    def listed_articles
      policy_scope(BetterTogether::PublicationArticle)
        .where(publication_issue_id: @issue.id)
        .reorder(position: :asc, start_page: :asc)
        .includes(:string_translations, :rich_text_translations, :platform, contributions: :author)
    end

    def load_contributors
      @page_images = readable_page_images
      ActiveRecord::Associations::Preloader.new(records: [@issue], associations: { contributions: :author }).call
      preload_bylines([@issue, *@articles])
      @contributors = BetterTogether::PublicationIssueContributors.new(@issue, @articles) do |record|
        helpers.contributor_display_visible_for?(record)
      end
    end

    def issue_params
      permitted = BetterTogether::PublicationIssue.permitted_attributes(destroy: true) - [:publication_volume_id]
      params.require(:publication_issue).permit(permitted)
    end

    def save_issue
      check_chosen_file
      attach_sent_file
      if @file_error
        @issue.valid?
        @issue.errors.add(:upload_id, @file_error)
        return false
      end

      save_issue_with_pages
    end

    def redirect_to_saved(created:)
      publish_file_if_due
      flash[:warning] = t('better_together.publications.form.file_not_public') if file_hidden_from_readers?
      redirect_to publication_issue_path(@publication.identifier, @volume.number, @issue.number,
                                         locale: I18n.locale),
                  notice: saved_notice(@issue, created:), status: :see_other
    end

    # Only an issue open to everyone opens its file: a sent one at once, a kept one on request.
    def publish_file_if_due
      asked = params.dig(:publication_issue, :make_file_public) == '1' && file_hidden_from_readers?
      return unless (asked || @sent_upload) && issue_open_to_everyone?

      # Attaching the blob touched the row, so work from a fresh copy.
      upload = @issue.upload.reload
      return unless policy(upload).update?

      upload.restore_attributes unless upload.update(privacy: 'public')
    end

    def issue_open_to_everyone?
      # Asked as a signed-out visitor, so a private or unpublished publication counts too.
      BetterTogether::PublicationIssuePolicy.new(nil, @issue).show?
    end

    def file_hidden_from_readers?
      @issue.privacy != 'private' && @issue.upload && @issue.upload.privacy != 'public'
    end
  end
end
