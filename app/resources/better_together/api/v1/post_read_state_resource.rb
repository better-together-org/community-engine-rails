# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # A person's own record of which discussions they have read, and when.
      class PostReadStateResource < ::BetterTogether::Api::ApplicationResource
        model_name '::BetterTogether::PostReadState'

        attributes :post_id, :last_read_at

        filters :post_id
      end
    end
  end
end
