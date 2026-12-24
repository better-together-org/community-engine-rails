# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSONAPI controller for publication issues; access is decided by its policy.
      class PublicationIssuesController < BetterTogether::Api::ApplicationController
        include BetterTogether::Api::PublicationCredentialLimit

        def index
          super
        end

        def show
          super
        end

        def create
          return head :forbidden unless file_allowed?

          super
        end

        def update
          return head :forbidden unless file_allowed?

          super
        end

        def destroy
          super
        end

        private

        # A file must be a PDF the writer may choose, or the one the issue already has.
        def file_allowed?
          id = params.dig(:data, :attributes, :upload_id)
          return true if id.blank? || id == BetterTogether::PublicationIssue.find_by(id: params[:id])&.upload_id

          file = BetterTogether::UploadPolicy::SelectableScope.new(current_user, BetterTogether::Upload)
                                                              .resolve.find_by(id:)
          file&.attached? && file.content_type == 'application/pdf'
        end
      end
    end
  end
end
