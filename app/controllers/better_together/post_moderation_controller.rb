# frozen_string_literal: true

module BetterTogether
  # Lock and pin controls on a post. PostPolicy decides who may use each.
  class PostModerationController < ApplicationController
    before_action :authenticate_user!
    before_action :disallow_robots
    before_action :set_post

    def lock
      moderate(locked_at: Time.current)
    end

    def unlock
      moderate(locked_at: nil)
    end

    def pin
      moderate(pinned_at: Time.current)
    end

    def unpin
      moderate(pinned_at: nil)
    end

    private

    def set_post
      @post = BetterTogether::Post.where(platform_id: Current.platform&.id).find(params[:id])
    end

    def moderate(attributes)
      authorize @post, :"#{action_name}?"
      @post.update!(attributes)
      redirect_to post_path(@post), status: :see_other, notice: t("better_together.posts.moderation.#{action_name}")
    end
  end
end
