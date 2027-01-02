# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSONAPI categories: list, read, create and update, including the colour.
      class CategoriesController < BetterTogether::Api::ApplicationController
        require_oauth_scopes :read_posts, :read, only: %i[index show]
        require_oauth_scopes :write_posts, :write, only: %i[create update]
      end
    end
  end
end
