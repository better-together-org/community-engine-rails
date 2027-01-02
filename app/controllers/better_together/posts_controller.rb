# frozen_string_literal: true

module BetterTogether
  # CRUD for BetterTogether::Post
  # rubocop:disable-next Metrics/ClassLength
  class PostsController < FriendlyResourceController
    include PostsIndexPreload
    include ChecksRequiredAgreements
    include FramedIndex
    prepend PlaceScopedIndex # ?settlement=<identifier> lists only what is located in that place

    # Prepended so this runs before the inherited :authorize_resource
    # before_action — otherwise Pundit's plain 404 (via authorize_resource's
    # local rescue) wins first and this friendlier redirect never fires.
    prepend_before_action :check_content_publishing_agreement, only: %i[new create]

    skip_before_action :resource_collection, only: :index

    def index
      @available_view_types = %w[card list table calendar map]
      @available_view_types << 'topics' if forum_views?
      @view_type = view_preference('index_view', default: 'card', allowed: @available_view_types)
      load_posts
      list_as_topics if @view_type == 'topics'
      load_categories
      load_authors
    end

    def show
      prepare_unread_marks
      super
    end

    def create
      BetterTogether::Authorship.with_creator(helpers.current_person) do
        super
      end
    end

    protected

    def resource_class
      ::BetterTogether::Post
    end

    def resource_collection
      @resources ||= policy_scope(resource_class)
                     .includes(*resource_class.card_render_includes)

      instance_variable_set("@#{resource_name(plural: true)}", @resources)
    end

    def resource_params
      super.tap do |attrs|
        attrs[:creator_id] = helpers.current_person&.id if action_name == 'create'
        attrs[:community_id] = community_context&.id if action_name == 'create' && attrs[:community_id].blank?
      end
    end

    def resource_instance(attrs = {})
      @resource ||= resource_class.new
      @resource.assign_attributes(attrs) if attrs.present?
      @resource.community_id ||= community_context&.id
      prefill_topic if starting_topic?

      instance_variable_set("@#{resource_name}", @resource)
      @resource
    end

    private

    def filter_params
      params.permit(:q, :order_by, :per_page, :page, :privacy, category_ids: [], author_ids: [])
    end

    def load_posts
      search_params = filter_params
      search_params[:community_ids] = scoped_community_ids

      @posts = PostsSearchFilter.call(
        relation: policy_scoped_resources,
        params: search_params
      ).with_translations
                                .includes(post_index_includes)
    end

    def starting_topic?
      action_name == 'new' && params[:topic].present? && forum_views?
    end

    # A topic started from the topics view arrives ready to publish to the community it was started in.
    def prefill_topic
      @resource.privacy = 'community'
      @resource.published_at ||= Time.current.change(sec: 0)
      category = policy_scope(BetterTogether::Category).find_by(id: params[:category_id].presence)
      @resource.category_ids = [category.id] if category
    end

    def forum_views?
      current_user.present? && BetterTogether::FeatureGate.enabled?('forum_views', actor: current_user)
    end

    # Shows what arrived since the last visit. The page itself reports the new visit once it is on screen, because
    # a preload on hover is not reading it.
    def prepare_unread_marks
      return unless forum_views? && @post.published_at&.past?

      @read_mark_url = read_post_path(@post.id)
      @unread_reply_ids = unread_since(read_before)
    end

    # Choosing Reply reloads the page, so that visit keeps the time the reader arrived with.
    def read_before
      return arrived_after if replying_here?

      at = BetterTogether::PostReadState.last_read_at(current_user.person, @post)
      session[:read_before] = { 'post' => @post.id, 'at' => at&.iso8601(6) }
      at
    end

    def replying_here?
      params[:reply_to].present? && session[:read_before].to_h['post'] == @post.id
    end

    def arrived_after
      kept = session[:read_before]['at']
      kept && Time.zone.parse(kept)
    end

    def unread_since(earlier)
      return [] unless earlier

      BetterTogether::TopicListing.new(user: current_user)
                                  .replies_since({ @post.id => earlier }, excluding: current_user.person)
                                  .fetch(@post.id, [])
    end

    def list_as_topics
      listing = BetterTogether::TopicListing.new(user: current_user)
      ordered = listing.order(@posts, pins_first: params[:community_id].present?)
      @posts = ordered.page(params[:page]).per(@posts.limit_value).includes(post_index_includes)
      summarise_topics(listing)
      prepare_start_a_topic
    end

    def summarise_topics(listing)
      @topic_summaries = listing.summaries(@posts.to_a)
      @unread_marks = BetterTogether::UnreadMarks.new(user: current_user).for(@posts.to_a)
    end

    # The button follows the same rule as the form, so it is checked on what it would create.
    def prepare_start_a_topic
      @new_topic = resource_class.new(community: community_context, platform: Current.platform)
      @topic_member = current_user.person.person_community_memberships.active
                                  .exists?(joinable_id: community_context&.id || Current.platform&.community_id)
    end

    # Inside one community, only the categories its posts use are offered.
    def load_categories
      used_by = policy_scoped_resources
      used_by = used_by.where(community_id: scoped_community_ids) if params[:community_id].present?
      @categories = ::BetterTogether::Category.used_by(used_by)
    end

    # Memoized so load_categories reuses load_posts' policy_scope(resource_class)
    # call instead of re-running the policy scope's query a second time on
    # every index request.
    def policy_scoped_resources
      @policy_scoped_resources ||= policy_scope(resource_class)
    end

    def load_authors
      author_ids = ::BetterTogether::Authorship
                   .where(
                     authorable_type: resource_class.name,
                     authorable_id: credited_post_ids,
                     author_type: 'BetterTogether::Person',
                     role: ::BetterTogether::Authorship::AUTHOR_ROLE
                   )
                   .select(:author_id)
                   .distinct

      @authors = ::BetterTogether::Person
                 .where(id: author_ids)
                 .i18n
                 .includes(:string_translations, profile_image_attachment: :blob)
                 .order(:name)
    end

    # The author filter names people, so it draws only on posts the viewer may see and that show their contributors.
    def credited_post_ids
      policy_scoped_resources.except(:includes, :preload, :eager_load, :order)
                             .preload(:community, platform: :community)
                             .to_a
                             .select(&:contributors_display_visible?)
                             .map(&:id)
    end

    # NOTE: intentionally NOT built on resource_class.permitted_attributes —
    # Post's own extra_permitted_attributes override (post.rb) silently
    # replaces the bare singleton method Translatable injects for
    # localized_attribute_list, so that chain never includes title_en/
    # content_en. Keep the explicit *resource_class.localized_attribute_list
    # call below as the workaround; only contributions_attributes (missing
    # entirely before this fix — same bug as pages_controller.rb) is added
    # directly here rather than pulled in through the broken chain.
    def permitted_attributes
      attrs = [
        :privacy,
        :published_at,
        :contributors_display_visibility,
        *resource_class.localized_attribute_list,
        *resource_class.extra_permitted_attributes,
        { contributions_attributes: BetterTogether::Authorship.permitted_attributes(id: true, destroy: true) }
      ]
      attrs.unshift(:community_id) if action_name == 'create'
      attrs
    end

    def community_context
      @community_context ||= resolved_community || helpers.host_community
    end

    def resolved_community
      community_id = params[:community_id].presence
      return if community_id.blank?

      BetterTogether::Community.friendly_find_in_platform(community_id)
    rescue ActiveRecord::RecordNotFound
      nil
    end

    def scoped_community_ids
      return single_community_ids if params[:community_id].present?

      community_ids = policy_scope(BetterTogether::Community).pluck(:id)
      host = helpers.host_community
      community_ids << host.id if host && !community_ids.include?(host.id) && policy(host).show?
      community_ids
    end

    def single_community_ids
      community_context ? [community_context.id] : []
    end
  end
end
