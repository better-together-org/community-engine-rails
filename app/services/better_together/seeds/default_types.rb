# frozen_string_literal: true

# rubocop:disable Metrics/ModuleLength, Metrics/AbcSize, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Layout/LineLength

module BetterTogether
  module Seeds
    # Core Community Engine types available to every packet.
    module DefaultTypes
      def self.register_all
        register_content
        register_navigation
        register_files_and_events
        register_contacts
        register_redirects
        register_rbac
        register_billing
        register_people
        register_authorships
      end

      def self.register_content
        Registry.register(:page) do
          model 'BetterTogether::Page'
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
          attributes :privacy
          translated :name, :description
          attachment :file
        end
        Registry.register(:event) do
          model 'BetterTogether::Event'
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

      # The catalog: plans, what each includes, and the products sold once. Money and processor state (prices at a
      # vendor, payment methods and their acknowledgement, taxes, agreements) are not seeded here: each has its own
      # gate and planter.
      def self.register_billing
        Registry.register(:billing_plan) do
          model 'BetterTogether::Billing::Plan'
          attributes :billing_interval, :interval_count, :amount_cents, :currency, :active, :listed,
                     :restricted_to_members, :grace_days, :renewal_lead_days, :accepted_payment_methods
          translated :name, :description
        end
        Registry.register(:billing_grant) do
          model 'BetterTogether::Billing::Grant'
          natural_key :kind, within: :product
          attributes :kind, :parameters
          reference :product, to: :billing_plan
          position :position
        end
        register_billing_products
      end

      # What a platform sells once: a product, the prices it is sold at (never changed once made, so keyed by amount) and what
      # it includes.
      def self.register_billing_products
        Registry.register(:billing_product) do
          model 'BetterTogether::Billing::Product'
          attributes :active, :listed, :restricted_to_members, :restricted_to_subscribers, :lifetime, :term_length, :term_unit
          translated :name, :description, :summary
        end
        Registry.register(:billing_price) do
          model 'BetterTogether::Billing::Price'
          natural_key :amount_cents, within: :product
          attributes :amount_cents, :currency, :active
          translated :label
          reference :product, to: :billing_product
        end
        Registry.register(:billing_product_grant) do
          model 'BetterTogether::Billing::Grant'
          natural_key :kind, within: :product
          attributes :kind, :parameters
          reference :product, to: :billing_product
          position :position
        end
        register_billing_requirements
      end

      # What a product needs of a buyer: one rule for any plan, or one for each plan it goes with.
      def self.register_billing_requirements
        Registry.register(:billing_product_requirement) do
          model 'BetterTogether::Billing::PurchaseRequirement'
          natural_key :prerequisite_kind, within: :dependent
          attributes :prerequisite_kind, :met_by, :on_prerequisite_end
          reference :dependent, to: :billing_product
        end
        Registry.register(:billing_product_plan_requirement) do
          model 'BetterTogether::Billing::PurchaseRequirement'
          natural_key by_refs: %i[dependent prerequisite]
          attributes :met_by, :on_prerequisite_end
          reference :dependent, to: :billing_product
          reference :prerequisite, to: :billing_plan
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

      private_class_method :register_content, :register_authorships, :register_navigation, :register_files_and_events,
                           :register_contacts, :register_redirects, :register_rbac, :register_billing, :register_billing_products,
                           :register_billing_requirements, :register_people
    end
  end
end
# rubocop:enable Metrics/ModuleLength, Metrics/AbcSize, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Layout/LineLength
