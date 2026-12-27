# frozen_string_literal: true

module BetterTogether
  # The tabs of a profile page (community or person), listed once. Each section says which viewers get it; that
  # check lives in code, so anything a steward stores later can only hide or reorder a section, never reveal one.
  # Host apps add their own from a `config.to_prepare` block:
  #
  #   BetterTogether::ProfileSections.register(:community, :venue, label: -> { t('venue.tab') },
  #                                            pane: 'venues/tab', after: :about)
  class ProfileSections
    ALWAYS = ->(_record) { true }

    # `key` is also the pane's DOM id. `label` and `visible` run in the view; `tab` overrides the standard link.
    # `hint` names the tab's title and aria label from the record's name.
    Section = Data.define(:key, :label, :visible, :pane, :tab, :hint)

    OWN_OR_MANAGED = ->(person) { current_person == person || current_person&.platform_manager? }

    class << self # rubocop:disable Metrics/ClassLength
      def for(owner)
        registry.fetch(owner.to_sym)
      end

      # rubocop:disable Metrics/ParameterLists
      # Adds a section, or replaces the one with the same key. It goes after +after+, else at the end.
      def register(owner, key, pane:, label: nil, visible: ALWAYS, tab: 'better_together/shared/profile_tab', after: nil,
                   hint: false)
        list = self.for(owner)
        key = key.to_s.dasherize
        list.reject! { |section| section.key == key }
        index = after && list.index { |section| section.key == after.to_s.dasherize }
        list.insert(index ? index + 1 : list.size, Section.new(key:, label:, visible:, pane:, tab:, hint:))
      end
      # rubocop:enable Metrics/ParameterLists

      private

      def registry
        @registry || build_registry
      end

      def build_registry
        @registry = { community: [], person: [] }
        register_community
        register_person
        @registry
      end

      def community_section(key, label, visible = ALWAYS)
        register(:community, key, label:, visible:, pane: "better_together/communities/sections/#{key.to_s.underscore}")
      end

      def person_section(key, label, visible = ALWAYS, hint: false)
        register(:person, key, label:, visible:, hint:, pane: "better_together/people/sections/#{key}")
      end

      def register_community # rubocop:disable Metrics/AbcSize
        community_section :about, -> { t('globals.tabs.about') }
        community_section :contact, -> { t('globals.tabs.contact') }, ->(c) { c.has_contact_details? }
        community_section :members, -> { t('globals.tabs.members') }, ->(c) { policy(c).view_members? }
        community_section :board, -> { t('better_together.governance.board.tab') },
                          ->(c) { c.is_a?(BetterTogether::GoverningBody) && policy(c).show? }
        community_section :roles_and_permissions, -> { t('globals.tabs.roles_and_permissions') },
                          ->(c) { policy(c).manage_roles? }
        community_section :usage, -> { t('globals.tabs.usage') }, ->(c) { policy(c).view_quota_usage? }
        community_section :pages, -> { BetterTogether::Page.model_name.human.pluralize },
                          ->(_) { @community_pages.any? }
        community_section :posts, -> { t('globals.tabs.posts') }
        community_section :events, -> { t('globals.tabs.events') }
      end

      def register_person
        person_section :about, -> { t('globals.tabs.about') }
        person_section :contact, -> { t('globals.tabs.contact') }
        person_section :calendar, -> { BetterTogether::Calendar.model_name.human }, OWN_OR_MANAGED, hint: true
        # The two override partials host apps already use.
        register(:person, :host_app, tab: 'better_together/people/sections/host_app_tab',
                                     pane: 'better_together/people/sections/host_app')
        register_person_records
      end

      def register_person_records # rubocop:disable Metrics/AbcSize
        person_section :pages, -> { BetterTogether::Page.model_name.human.pluralize },
                       ->(_) { @authored_pages.any? }
        person_section :contributions, -> { t('better_together.people.show.contributions_tab') },
                       ->(_) { @contributed_pages.any? || @contributed_posts.any? }
        person_section :service, -> { t('better_together.governance.service.tab') }, ->(_) { @service_terms.present? }
        register_person_private
      end

      def register_person_private # rubocop:disable Metrics/AbcSize
        person_section :platforms, -> { BetterTogether::Platform.model_name.human.pluralize },
                       ->(p) { p.person_platform_memberships.size.positive? && instance_exec(p, &OWN_OR_MANAGED) }
        person_section :communities, -> { BetterTogether::Community.model_name.human.pluralize },
                       ->(p) { p.person_community_memberships.size.positive? && instance_exec(p, &OWN_OR_MANAGED) }
        person_section :permissions, -> { BetterTogether::ResourcePermission.model_name.human.pluralize },
                       ->(p) { p.role_resource_permissions.size.positive? && instance_exec(p, &OWN_OR_MANAGED) }
        person_section :agreements, -> { BetterTogether::Agreement.model_name.human.pluralize },
                       ->(p) { @agreement_participants.any? && policy(p).update? },
                       hint: true
      end
    end
  end
end
