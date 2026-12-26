# frozen_string_literal: true

module BetterTogether
  # Records that the signed-in person has read a discussion, when the post page reports it is on screen.
  class PostReadStatesController < ApplicationController
    before_action :authenticate_user!

    def create
      return head :not_found unless BetterTogether::FeatureGate.enabled?('forum_views', actor: current_user)

      post = BetterTogether::Post.find(params[:id])
      authorize BetterTogether::PostReadState.new(person: current_user.person, post:, platform: post.platform), :create?
      BetterTogether::PostReadState.read!(current_user.person, post)
      head :no_content
    end
  end
end
