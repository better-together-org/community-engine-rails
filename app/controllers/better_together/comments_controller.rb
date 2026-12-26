# frozen_string_literal: true

module BetterTogether
  # Handles creating and removing comments on commentable records (MVP: posts).
  class CommentsController < ApplicationController
    include PerUserThrottling

    throttle_per_user :comment_create, only: %i[create update]

    include ChecksRequiredAgreements

    before_action :authenticate_user!
    before_action :disallow_robots
    before_action :check_content_publishing_agreement, only: :create
    before_action :set_comment, only: %i[edit update destroy hide restore]

    def create
      @commentable = resolve_commentable
      return render_invalid_commentable unless @commentable

      save_reply

      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to polymorphic_path(@commentable) }
      end
    end

    def edit
      authorize @comment
    end

    def update
      authorize @comment
      return render :edit, status: :unprocessable_entity unless @comment.update(words_params)

      respond_with_comment
    end

    def destroy
      authorize @comment
      @comment.remove!
      respond_with_comment
    end

    def hide
      authorize @comment
      @comment.hide!(current_user.person)
      respond_with_comment
    end

    def restore
      authorize @comment
      @comment.restore!
      respond_with_comment
    end

    private

    def respond_with_comment
      respond_to do |format|
        format.turbo_stream { render :replace }
        format.html { redirect_to polymorphic_path(@comment.commentable, anchor: @comment.anchor_id) }
      end
    end

    def save_reply
      reply = ReplyCreator.new(commentable: @commentable, user: current_user,
                               reply_to_id: comment_params[:reply_to_id].presence, **words_params)
      @comment = reply.comment
      authorize @comment
      reply.call
      flash[:alert] = @comment.errors.full_messages.to_sentence if @comment.errors.any?
    end

    # Plain find, not policy_scope(Comment).find: the Scope's excluding_blocked_for(agent)
    # would 404 a moderator trying to delete a comment from someone they've personally
    # blocked, even though authorize below (community_content_manager?/platform_manager?)
    # would otherwise permit it. policy_scope stays reserved for the visible-comments list.
    def set_comment
      @comment = Comment.find(params[:id])
    end

    def resolve_commentable
      klass = BetterTogether::SafeClassResolver.resolve(
        params[:commentable_type],
        allowed: BetterTogether::Commentable.included_in_models.map(&:name)
      )
      return nil unless klass

      klass.find_by(id: params[:commentable_id])
    end

    def render_invalid_commentable
      skip_authorization
      head :not_found
    end

    def comment_params
      params.require(:comment).permit(:content, :rich_content, :reply_to_id)
    end

    # Formatting is accepted only where the gate allows it, or on a reply that already has some.
    def words_params
      return { rich_content: comment_params[:rich_content] } if comment_params.key?(:rich_content) && rich_allowed?

      { content: comment_params[:content] }
    end

    def rich_allowed?
      @comment&.rich_content.present? || helpers.rich_replies?
    end
  end
end
