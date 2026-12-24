# frozen_string_literal: true

module BetterTogether
  # Who may manage and who may read publication records. Managing belongs to the publication
  # community's content managers. A platform manager's role covers the platform's editorial
  # community and published non-private records, not drafts or private ones elsewhere.
  module PublicationAccess
    extend ActiveSupport::Concern
    include SelfServicePublishablePolicy
    include PlatformEditorialContent

    def index? = true
    def show? = on_this_platform? && (manage? || readable?)
    # Attached covers are served only to someone who may read the record.
    alias download? show?
    def create? = user.present? && on_this_platform? && manage?
    alias new? create?
    def update? = user.present? && record_on_current_platform? && manage?
    alias edit? update?
    def destroy? = update?

    private

    # The record and its parent, whichever already name a platform, must name this one.
    def on_this_platform?
      return true if record.is_a?(Class)

      [record.platform_id, parent_platform_id].compact.all? { |id| id == current_platform&.id }
    end

    # A publication's parent is its community; everything else hangs from a publication.
    def parent_platform_id
      record == publication ? record.community&.platform_id : publication&.platform_id
    end

    def manage?
      return create_somewhere? if record.is_a?(Class) || publication&.community.nil?

      community_content_manager?(publication.community) || platform_editorial_manager?
    end

    def create_somewhere?
      platform_manager?(current_platform) || community_content_manager?(current_platform&.community) ||
        manages_a_community_here?
    end

    def manages_a_community_here?
      return false unless agent

      agent.person_community_memberships.active.map(&:joinable).any? do |community|
        community.platform_id == current_platform&.id && community_content_manager?(community)
      end
    end

    def community_content_manager?(community)
      community.present? && permitted_to?('manage_community_content', community)
    end

    def platform_editorial_manager?
      platform_manager?(publication) &&
        (platform_editorial_community?(publication.community_id, publication.platform) || openly_published?)
    end

    def openly_published?
      # Unsaved values, the record's own or a parent's, cannot open the way to creating it.
      return false if record.new_record? && [publication, visibility_source].any?(&:new_record?)

      [publication, visibility_source].all? { |shown| shown.published? && shown.privacy != 'private' }
    end

    def readable?
      visibility_source.published? && public_or_member_scoped_community?(visibility_source) && parent_readable?
    end
  end
end
