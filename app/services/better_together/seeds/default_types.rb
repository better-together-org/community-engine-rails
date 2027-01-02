# frozen_string_literal: true

# rubocop:disable Metrics/ModuleLength, Metrics/AbcSize, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Layout/LineLength

module BetterTogether
  module Seeds
    # Core Community Engine types available to every packet.
    module DefaultTypes
      def self.register_all
        register_content
        register_discussions
        register_navigation
        register_files_and_events
        register_contacts
        register_redirects
        register_rbac
        register_people
        register_notices
        register_follows
        register_authorships
        register_support
      end

      # Private correspondence: only the operator's full export carries it, and planting it tells nobody.
      def self.register_support
        Registry.register(:support_request) do
          model 'BetterTogether::SupportRequest'
          natural_key :created_at, via_attribute: true
          attributes :subject, :category, :status, :source, :guest_name, :guest_email, :guest_locale,
                     :confirmed_at, :resolved_at, :closed_at, :created_at
          reference :requester, to: :person, optional: true
          reference :assignee, to: :person, optional: true
          reference :parent, to: :support_request, optional: true
          depends_on :person_platform_membership
          # Only requests this platform answers itself. One addressed to another platform stays behind, with
          # its thread: the packet cannot say who would be allowed to read it where it is planted.
          export_scope do |platform|
            BetterTogether::SupportRequest.confirmed.where(platform_id: platform.id, recipient_platform_id: platform.id)
                                          .order(:created_at)
          end
          before_save { |request, _platform| request.planted = true }
          viewer_scoped { |rows, _viewer, _platform| rows.none }
        end
        Registry.register(:support_message) do
          model 'BetterTogether::SupportMessage'
          natural_key :created_at, within: :support_request, via_attribute: true
          attributes :body, :kind, :source, :from_guest, :created_at
          attachment :files, many: true
          reference :support_request, to: :support_request
          reference :author, to: :person, optional: true
          before_save { |message, _platform| message.planted = true }
          viewer_scoped { |rows, _viewer, _platform| rows.none }
        end
        Registry.register(:support_event) do
          model 'BetterTogether::SupportEvent'
          natural_key :created_at, within: :support_request, via_attribute: true
          attributes :action, :created_at
          reference :support_request, to: :support_request
          reference :actor, to: :person, optional: true
          viewer_scoped { |rows, _viewer, _platform| rows.none }
        end
      end

      def self.register_content
        Registry.register(:page) do
          model 'BetterTogether::Page'
          viewer_scoped
          attributes :slug, :privacy, :meta_description, :keywords, :layout, :template, :published_at, :show_title
          protectable
          translated :title, :content, :seo_title
          reference :community, to: :community, optional: true
          reference :sidebar_nav, to: :navigation_area, optional: true
          attachment :feature_image
        end
        Registry.register(:content_block) do
          model 'BetterTogether::Content::Block'
          sti :type, allowed: -> { BetterTogether::Seeds::DefaultTypes.content_block_types },
                     profile: ->(klass) { BetterTogether::Seeds::DefaultTypes.content_block_profile(klass) }
          attributes :privacy, :visible, :css_settings, :html_attributes, :content_data, :media_settings, :template_path
          translated :content
          attachment :background_image_file
          viewer_scoped { |rows, viewer, platform| BetterTogether::Seeds::DefaultTypes.visible_blocks(rows, viewer, platform) }
        end
        Registry.register(:page_block) do
          model 'BetterTogether::Content::PageBlock'
          natural_key by_refs: %i[page block]
          reference :page, to: :page
          reference :block, to: :content_block
          position :position
          export_scope { |platform| BetterTogether::Content::PageBlock.where(page_id: BetterTogether::Page.where(platform_id: platform.id).select(:id)) }
        end
      end

      # What one block subclass adds to the base block: its own translated fields, attachments (the base
      # `background_image_file` stays declared on the type) and the records it points at through content_data ids.
      def self.content_block_profile(klass)
        {
          translated: klass.respond_to?(:mobility_attributes) ? klass.mobility_attributes.map(&:to_sym) : [],
          attachments: klass.reflect_on_all_attachments.map(&:name),
          references: klass.respond_to?(:seed_references) ? klass.seed_references : {}
        }
      end

      # Block subclasses are autoloaded, so load them before asking for descendants (outside eager-load
      # environments the list is otherwise empty).
      def self.content_block_types
        Rails.autoloaders.main.eager_load_dir(BetterTogether::Engine.root.join('app/models/better_together/content').to_s)
        BetterTogether::Content::Block.descendants.map(&:name)
      end

      # Categories, posts and replies. A reply has no identifier, so it is found again by its post and the
      # moment it was written.
      def self.register_discussions
        Registry.register(:category) do
          model 'BetterTogether::Category'
          sti :type, allowed: -> { BetterTogether::Seeds::DefaultTypes.category_types }
          natural_key :identifier, via_attribute: true
          attributes :identifier, :privacy, :icon, :color
          protectable
          translated :name, :description
          attachment :cover_image
          position :position
        end
        Registry.register(:post) do
          model 'BetterTogether::Post'
          attributes :privacy, :published_at, :pinned_at, :locked_at, :contributors_display_visibility
          translated :title, :content
          attachment :cover_image
          # Required: a post whose community is not in the packet is left out, never moved to another community.
          reference :community, to: :community
          reference :creator, to: :person, optional: true
          viewer_scoped
          # A planted post is history: followers are not told about it, and planting it follows nothing.
          before_save { |post, _platform| post.followers_notified_at ||= Time.current }
        end
        Registry.register(:categorization) do
          model 'BetterTogether::Categorization'
          natural_key by_refs: %i[category categorizable]
          reference :category, to: :category
          reference :categorizable, to: %i[post page event]
          # A record's categories are read by the type name its class declares, not the polymorphic default.
          before_save do |categorization, _platform|
            owner = categorization.categorizable
            categorization.category_type = owner.class.category_class_name if owner.class.respond_to?(:category_class_name)
          end
        end
        Registry.register(:comment) do
          model 'BetterTogether::Comment'
          natural_key :created_at, within: :commentable, via_attribute: true
          attributes :content, :rich_content_html, :created_at, :edited_at, :hidden_at, :removed_at
          reference :commentable, to: :post
          reference :reply_to, to: :comment, optional: true
          reference :creator, to: :person, optional: true
          reference :hidden_by, to: :person, optional: true
          viewer_scoped
        end
        Registry.register(:post_read_state) do
          model 'BetterTogether::PostReadState'
          natural_key by_refs: %i[person post]
          attributes :last_read_at
          reference :person, to: :person
          reference :post, to: :post
          # Only the operator's full export carries what people have read.
          viewer_scoped { |rows, _viewer, _platform| rows.none }
        end
        Registry.register(:comment_config) do
          model 'BetterTogether::CommentConfig'
          natural_key by_refs: %i[commentable]
          attributes :permission, :visibility
          reference :commentable, to: :post
        end
      end

      # The same rule as downloading one upload: public, or the viewer's own.
      def self.downloadable(rows, viewer)
        rows.where(privacy: 'public').or(rows.where(creator_id: viewer.person&.id))
      end

      # Blocks on pages the viewer can see, plus their own blocks that are on no page at all.
      def self.visible_blocks(rows, viewer, platform)
        pages = BetterTogether::Page.where(platform_id: platform.id)
        links = BetterTogether::Content::PageBlock
        rows.where(id: links.where(page_id: exportable_pages(pages, viewer).select(:id)).select(:block_id))
            .or(rows.where(creator_id: viewer.person&.id)
                    .where.not(id: links.where(page_id: pages.select(:id)).select(:block_id)))
      end

      # Pages the export keeps: visible to the viewer and in no community, or one they can see.
      def self.exportable_pages(pages, viewer)
        ids = lambda do |model|
          Pundit.policy_scope!(viewer, model).reorder(nil).reselect(model.arel_table[:id])
        end
        kept = pages.where(id: ids.call(BetterTogether::Page))
        communities = exportable_communities(BetterTogether::Community.all, viewer, Current.platform)
        kept.where(community_id: nil).or(kept.where(community_id: communities.select(:id)))
      end

      # Communities the viewer can see, and the platform's own: managers already read its posts and pages.
      def self.exportable_communities(rows, viewer, platform)
        visible = Pundit.policy_scope!(viewer, BetterTogether::Community)
                        .reorder(nil).reselect(BetterTogether::Community.arel_table[:id])
        rows.where(id: visible).or(rows.where(id: platform.community_id))
      end

      # Public accounts, and private ones of a community or platform the viewer may edit.
      def self.viewable_accounts(rows, viewer)
        ids = rows.includes(contact_detail: :contactable).select do |account|
          owner = account.contact_detail&.contactable
          account.privacy == 'public' || (owner && Pundit.policy!(viewer, owner).update?)
        end
        rows.where(id: ids.map(&:id))
      end

      def self.category_types
        %w[BetterTogether::Category BetterTogether::EventCategory BetterTogether::Joatu::Category]
      end

      def self.register_navigation
        Registry.register(:navigation_area) do
          model 'BetterTogether::NavigationArea'
          attributes :visible, :style
          protectable
          translated :name
        end
        Registry.register(:navigation_item) do
          model 'BetterTogether::NavigationItem'
          attributes :item_type, :url, :icon, :route_name, :visible, :privacy, :visibility_strategy,
                     :permission_identifier
          protectable
          translated :title
          reference :navigation_area, to: :navigation_area
          reference :parent, to: :navigation_item, optional: true
          reference :linkable, to: %i[page community], optional: true
          position :position
        end
      end

      def self.register_files_and_events
        Registry.register(:upload) do
          model 'BetterTogether::Upload'
          viewer_scoped { |rows, viewer, _platform| BetterTogether::Seeds::DefaultTypes.downloadable(rows, viewer) }
          attributes :privacy
          translated :name, :description
          attachment :file
        end
        Registry.register(:event) do
          model 'BetterTogether::Event'
          viewer_scoped
          attributes :privacy, :starts_at, :ends_at, :duration_minutes, :timezone, :registration_url, :status
          translated :name, :description
          attachment :cover_image
          # Events need a host; seeds have no creator, so the target platform's community hosts them.
          before_save do |event, platform|
            event.event_hosts.build(host: platform.community) if event.event_hosts.empty? && platform.community
          end
        end
      end

      def self.register_contacts
        Registry.register(:community) do
          model 'BetterTogether::Community'
          viewer_scoped { |rows, viewer, platform| BetterTogether::Seeds::DefaultTypes.exportable_communities(rows, viewer, platform) }
          attributes :privacy
          translated :name, :description
          attachment :cover_image
          attachment :logo
        end
        Registry.register(:contact_detail) do
          model 'BetterTogether::ContactDetail'
          natural_key :name, within: :contactable
          attributes :role
          reference :contactable, to: %i[community platform]
        end
        Registry.register(:social_media_account) do
          model 'BetterTogether::SocialMediaAccount'
          natural_key :platform_name, within: :contact_detail
          attributes :platform_name, :handle, :url, :privacy
          viewer_scoped { |rows, viewer, _platform| BetterTogether::Seeds::DefaultTypes.viewable_accounts(rows, viewer) }
          reference :contact_detail, to: :contact_detail
        end
        Registry.register(:platform) do
          model 'BetterTogether::Platform'
          platform_column nil
          attributes :time_zone, :host_url
          translated :name, :description
          attachment :profile_image
          attachment :cover_image
        end
      end

      # Redirects are matched on from_path (an attribute, since a URL path is not a valid packet key),
      # unique per platform.
      def self.register_redirects
        Registry.register(:redirect) do
          model 'BetterTogether::Redirect'
          natural_key :from_path, via_attribute: true
          attributes :from_path, *BetterTogether::Redirect::SEED_ATTRIBUTES
        end
      end

      def self.register_rbac
        Registry.register(:resource_permission) do
          model 'BetterTogether::ResourcePermission'
          attributes :action, :target, :resource_type
          protectable
          position :position
        end
        Registry.register(:role) do
          model 'BetterTogether::Role'
          attributes :resource_type
          protectable
          translated :name, :description
          position :position
        end
        Registry.register(:role_resource_permission) do
          model 'BetterTogether::RoleResourcePermission'
          natural_key by_refs: %i[role resource_permission]
          reference :role, to: :role
          reference :resource_permission, to: :resource_permission
          export_scope { |platform| BetterTogether::RoleResourcePermission.where(role_id: BetterTogether::Role.where(platform_id: platform.id).select(:id)) }
        end
      end

      # People and their memberships travel in a full export. Accounts (credentials) never do: a person
      # is re-linked to an account when its owner claims it on the new host.
      def self.register_people
        Registry.register(:person) do
          model 'BetterTogether::Person'
          viewer_scoped
          attributes :privacy
          translated :name, :description
          attachment :profile_image
        end
        Registry.register(:person_platform_membership) do
          model 'BetterTogether::PersonPlatformMembership'
          natural_key by_refs: %i[member joinable role]
          platform_column nil
          attributes :status, :starts_at, :ends_at
          reference :member, to: :person
          reference :joinable, to: :platform
          reference :role, to: :role
          export_scope { |platform| BetterTogether::PersonPlatformMembership.where(joinable_id: platform.id) }
        end
        Registry.register(:person_community_membership) do
          model 'BetterTogether::PersonCommunityMembership'
          natural_key by_refs: %i[member joinable role]
          attributes :status, :starts_at, :ends_at
          reference :member, to: :person
          reference :joinable, to: :community
          reference :role, to: :role
          export_scope { |platform| BetterTogether::PersonCommunityMembership.where(joinable_id: BetterTogether::Community.where(platform_id: platform.id).select(:id)) }
        end
      end

      # Broadcasts are history once they leave their platform: planting sends nothing, and whatever had not
      # been sent arrives canceled, so it can never be sent from the copy. Who was picked is not carried.
      def self.register_notices
        Registry.register(:broadcast) do
          model 'BetterTogether::Broadcast'
          natural_key :created_at, within: :sender, via_attribute: true
          attributes :kind, :status, :scheduled_at, :sent_at, :recipient_count, :created_at
          translated :subject, :body
          reference :sender, to: :person
          reference :sent_by, to: :person, optional: true
          reference :community, to: :community, optional: true
          viewer_scoped
          # On every write, not only the first: a later managed packet must not revive a canceled copy, and what
          # was sent here stays sent.
          before_save do |broadcast, _platform|
            next broadcast.status = 'sent' if broadcast.status_in_database == 'sent'

            broadcast.status = 'canceled' unless broadcast.sent?
          end
        end
      end

      # Follows are personal: only the operator's full export carries them.
      def self.register_follows
        Registry.register(:follow) do
          model 'BetterTogether::Follow'
          natural_key by_refs: %i[person followable community]
          attributes :state
          reference :person, to: :person
          reference :followable, to: %i[post category community]
          reference :community, to: :community, optional: true
          viewer_scoped { |rows, _viewer, _platform| rows.none }
        end
      end

      # Who wrote, edited or illustrated a page. A planted credit is history, not news: nobody is notified.
      def self.register_authorships
        Registry.register(:authorship) do
          model 'BetterTogether::Authorship'
          natural_key by_refs: %i[author authorable], matching: %i[role]
          attributes :role, :contribution_type
          reference :author, to: :person
          reference :authorable, to: :page
          position :position
          before_save { |authorship, _platform| authorship.skip_notifications = true }
        end
      end

      private_class_method :register_content, :register_discussions, :register_authorships, :register_navigation,
                           :register_files_and_events, :register_contacts, :register_redirects, :register_rbac,
                           :register_people, :register_notices, :register_follows
    end
  end
end
# rubocop:enable Metrics/ModuleLength, Metrics/AbcSize, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Layout/LineLength
