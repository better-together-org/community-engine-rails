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
    def show? = manage? || readable?
    def create? = user.present? && manage?
    alias new? create?
    def update? = user.present? && record_on_current_platform? && manage?
    alias edit? update?
    def destroy? = update?

    private

    def manage?
      return create_somewhere? if record.is_a?(Class) || publication.nil?

      community_content_manager?(publication.community) || platform_editorial_manager?
    end

    def create_somewhere?
      community = current_platform&.community
      platform_manager?(current_platform) || community_content_manager?(community)
    end

    def community_content_manager?(community)
      community.present? && permitted_to?('manage_community_content', community)
    end

    def platform_editorial_manager?
      platform_manager?(publication) &&
        (platform_editorial_community?(publication.community_id, publication.platform) || openly_published?)
    end

    def openly_published?
      [publication, visibility_source].all? { |shown| shown.published? && shown.privacy != 'private' }
    end

    def readable?
      return false unless record_on_current_platform?

      visibility_source.published? && public_or_member_scoped_community?(visibility_source) && parent_readable?
    end
  end
end
