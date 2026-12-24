# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSONAPI controller for publication articles; access is decided by its policy.
      class PublicationArticlesController < BetterTogether::Api::ApplicationController
        include BetterTogether::Api::PublicationCredentialLimit

        def index
          super
        end

        def show
          super
        end

        def create
          super
        end

        def update
          super
        end

        def destroy
          super
        end
      end
    end
  end
end
