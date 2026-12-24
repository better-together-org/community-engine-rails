# frozen_string_literal: true

module BetterTogether
  # Page pictures sent with the issue form. A file's name ends with its page number.
  module PublicationIssuePageFiles
    extend ActiveSupport::Concern

    PAGE_NUMBER = /(\d{1,4})\.[a-z0-9]+\z/i

    private

    def readable_page_images
      policy_scope(BetterTogether::PublicationIssuePage)
        .where(publication_issue_id: @issue.id)
        .with_attached_image
        .select { |page| policy(page).show? }
        .index_by(&:number)
    end

    def sent_page_images
      Array(params.dig(:publication_issue, :page_images)).compact_blank
    end

    # Saves the issue and its pictures together; a bad picture saves neither.
    def save_issue_with_pages
      saved = false
      BetterTogether::PublicationIssue.transaction(requires_new: true) do
        saved = @issue.valid? && numbered_page_images? && @issue.save && page_images_stored?
        raise ActiveRecord::Rollback unless saved
      end
      saved
    end

    def numbered_page_images?
      unnamed = sent_page_images.reject { |file| file.original_filename.match?(PAGE_NUMBER) }
      return true if unnamed.empty?

      @issue.errors.add(:base, t('better_together.publications.form.page_image_name',
                                 name: unnamed.map(&:original_filename).to_sentence))
      false
    end

    def page_images_stored?
      @issue.pages.destroy_all if params.dig(:publication_issue, :remove_page_images) == '1'
      sent_page_images.all? { |file| page_image_saved?(file) }
    end

    def page_image_saved?(file)
      page = @issue.pages.find_or_initialize_by(number: file.original_filename[PAGE_NUMBER, 1].to_i)
      page.image.attach(file)
      return true if page.save

      @issue.errors.add(:base, "#{file.original_filename}: #{page.errors.full_messages.to_sentence}")
      false
    end
  end
end
