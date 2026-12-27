# frozen_string_literal: true

# rubocop:disable Metrics/AbcSize, Metrics/ClassLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Layout/LineLength, Style/MultilineBlockChain, Metrics/MethodLength

module AccessContractProbe
  # One probe per contract resource. Each declares its actions, builds its fixture
  # records, and says which persona and state pairs can occur together.
  module Resources
    def self.build(world)
      [CommunityProbe, MembershipProbe, InvitationProbe, PersonProbe, BlockProbe, ContactDetailProbe, JoatuOfferProbe,
       JoatuRequestProbe, PlatformProbe, UploadProbe, RecordPickerProbe, PublicationProbe, PublicationVolumeProbe,
       PublicationIssueProbe, PublicationArticleProbe, PublicationIssuePageProbe, PostProbe, CommentProbe, CategoryProbe,
       OauthApplicationProbe]
        .to_h do |klass|
        probe = klass.new(world)
        [probe.key, probe]
      end
    end

    # Shared behaviour. Subclasses define KEY, POLICY, MODEL, ACTIONS and the fixture builders.
    class Base
      include FactoryBot::Syntax::Methods

      attr_reader :world

      def initialize(world)
        @world = world
        build_fixtures
      end

      def key = self.class::KEY
      def actions = self.class::ACTIONS

      def evaluate(action, persona, state)
        return 'na' unless applicable?(persona, state)

        actor = actor_for(persona, state)
        spec = actions.fetch(action)
        case spec
        when :scope then scope_result(actor, state)
        when :match then match_result(actor, state)
        else policy_result(actor, spec, state)
        end
      rescue StandardError => e
        "error:#{e.class.name.demodulize}"
      end

      private

      # A person's own community: it gets the community personas and its person holds the Organizer role.
      def background_community(owner)
        community = owner.person.community
        world.join(community, owner.person, 'community_organizer')
        world.join_personas(community)
        community
      end

      def policy_class = self.class::POLICY.constantize
      def model_class = self.class::MODEL.constantize

      def policy_result(actor, spec, state)
        method, target = spec
        record = target == :class ? model_class : record_for(target, state)
        policy_class.new(actor, record).public_send(method) ? 'allow' : 'deny'
      end

      def scope_result(actor, state)
        resolved = policy_class::Scope.new(actor, model_class).resolve
        resolved.where(id: record_for(:subject, state).id).exists? ? 'allow' : 'deny'
      end

      def actor_for(persona, state)
        persona == 'record_owner' ? owner_for(state) : world.user_for(persona)
      end

      # Class-level and create checks have no record, so owner personas cannot occur there.
      def applicable?(persona, state)
        return false if %w[any new].include?(state) && %w[record_owner blocked_user].include?(persona)

        true
      end

      def make_privacy(record, privacy)
        record.update_columns(privacy:)
        record.reload
      end
    end

    # Communities in each privacy state, all created by the same owner.
    class CommunityProbe < Base
      KEY = 'community'
      POLICY = 'BetterTogether::CommunityPolicy'
      MODEL = 'BetterTogether::Community'
      ACTIONS = {
        'index' => %i[index? class], 'show' => %i[show? subject], 'create' => %i[create? new],
        'update' => %i[update? subject], 'destroy' => %i[destroy? subject],
        'manage_integrations' => %i[manage_integrations? subject], 'create_events' => %i[create_events? subject],
        'view_members' => %i[view_members? subject], 'manage_roles' => %i[manage_roles? subject],
        'view_quota_usage' => %i[view_quota_usage? subject], 'download' => %i[download? subject],
        'suspend' => %i[suspend? subject], 'quarantine' => %i[quarantine? subject], 'hide' => %i[hide? subject],
        'scope' => :scope
      }.freeze

      def record_for(target, state)
        return BetterTogether::Community.new if target == :new

        @communities.fetch(state)
      end

      def owner_for(_state) = @owner

      private

      def build_fixtures
        @owner = world.new_user
        @communities = %w[public community private].to_h do |privacy|
          community = create(:better_together_community, creator: @owner.person, privacy: 'private')
          make_privacy(community, privacy)
          world.join_personas(community)
          [privacy, community]
        end
        @communities['background'] = background_community(@owner)
      end
    end

    # A private community with one target member; "own" is the target's own membership.
    class MembershipProbe < Base
      KEY = 'person_community_membership'
      POLICY = 'BetterTogether::PersonCommunityMembershipPolicy'
      MODEL = 'BetterTogether::PersonCommunityMembership'
      ACTIONS = {
        'index' => %i[index? class], 'show' => %i[show? subject], 'create' => %i[create? new],
        'edit' => %i[edit? subject], 'destroy' => %i[destroy? subject], 'scope' => :scope
      }.freeze

      def record_for(target, state)
        membership = state == 'background' ? @background_membership : @membership
        return membership unless target == :new

        BetterTogether::PersonCommunityMembership.new(joinable: membership.joinable, member: @target.person,
                                                      role: membership.role)
      end

      def owner_for(_state) = @target

      private

      def build_fixtures
        @community = create(:better_together_community, creator: world.new_user.person, privacy: 'private')
        world.join_personas(@community)
        @target = world.new_user
        @membership = world.join(@community, @target.person, 'community_member')
        @background_membership = world.join(background_community(world.new_user), @target.person, 'community_member')
      end

      def applicable?(persona, state)
        return false if persona == 'blocked_user'
        return persona == 'record_owner' if state == 'own'
        return persona != 'record_owner' if state == 'someone_elses'

        persona != 'record_owner'
      end
    end

    # A pending invitation to a private community; "own" is the inviter.
    class InvitationProbe < Base
      KEY = 'community_invitation'
      POLICY = 'BetterTogether::CommunityInvitationPolicy'
      MODEL = 'BetterTogether::CommunityInvitation'
      ACTIONS = {
        'index' => %i[index? class], 'show' => %i[show? subject], 'create' => %i[create? subject],
        'destroy' => %i[destroy? subject], 'resend' => %i[resend? subject], 'scope' => :scope
      }.freeze

      def record_for(_target, state) = state == 'background' ? @background_invitation : @invitation
      def owner_for(_state) = @inviter

      private

      def build_fixtures
        @community = create(:better_together_community, creator: world.new_user.person, privacy: 'private')
        world.join_personas(@community)
        @inviter = world.new_user
        @invitation = create(:better_together_community_invitation, invitable: @community, inviter: @inviter.person,
                                                                    status: 'pending')
        @background_invitation = create(:better_together_community_invitation,
                                        invitable: background_community(world.new_user), inviter: @inviter.person,
                                        status: 'pending')
      end

      def applicable?(persona, state)
        return false if persona == 'blocked_user'
        return persona == 'record_owner' if state == 'own'
        return persona != 'record_owner' if state == 'someone_elses'

        persona != 'record_owner'
      end
    end

    # People in each privacy state, all members of one shared community with the community personas.
    class PersonProbe < Base
      KEY = 'person'
      POLICY = 'BetterTogether::PersonPolicy'
      MODEL = 'BetterTogether::Person'
      ACTIONS = {
        'index' => %i[index? class], 'show' => %i[show? subject], 'create' => %i[create? new],
        'update' => %i[update? subject], 'destroy' => %i[destroy? subject], 'download' => %i[download? subject],
        'show_identity' => %i[show_identity? subject], 'change_visibility' => %i[change_visibility? subject],
        'suspend' => %i[suspend? subject], 'restore' => %i[restore? subject], 'scope' => :scope
      }.freeze

      attr_reader :subjects

      def record_for(target, state)
        return BetterTogether::Person.new if target == :new
        return @unclaimed if state == 'unclaimed'

        @subjects.fetch(state).person
      end

      def owner_for(state) = @subjects.fetch(state)

      private

      def build_fixtures
        @shared = create(:better_together_community, creator: world.new_user.person, privacy: 'private')
        world.join_personas(@shared)
        world.join_platform_personas
        # A claimed profile has a confirmed user; its fixture is a public profile.
        @subjects = %w[public community private claimed].to_h do |state|
          privacy = state == 'claimed' ? 'public' : state
          user = world.new_user
          make_privacy(user.person, privacy)
          world.join(@shared, user.person, 'community_member')
          BetterTogether::PersonBlock.create!(blocker: user.person, blocked: world.user_for('blocked_user').person,
                                              platform: world.host)
          [state, user]
        end
        @unclaimed = make_privacy(create(:better_together_person), 'public')
      end

      def applicable?(persona, state)
        return false if state == 'unclaimed' && persona == 'record_owner'

        super
      end
    end

    # A block placed by the target person; "own" is the blocker, "blocked_user" is the blocked person.
    class BlockProbe < Base
      KEY = 'person_block'
      POLICY = 'BetterTogether::PersonBlockPolicy'
      MODEL = 'BetterTogether::PersonBlock'
      ACTIONS = {
        'index' => %i[index? class], 'show' => %i[show? subject], 'create' => %i[create? new],
        'destroy' => %i[destroy? subject], 'scope' => :scope
      }.freeze

      def record_for(target, _state)
        return @block unless target == :new

        BetterTogether::PersonBlock.new(blocker: @blocker.person, blocked: @blocked.person, platform: world.host)
      end

      def owner_for(_state) = @blocker

      private

      def build_fixtures
        @blocker = world.new_user
        @blocked = world.user_for('blocked_user')
        @block = BetterTogether::PersonBlock.create!(blocker: @blocker.person, blocked: @blocked.person, platform: world.host)
      end

      def applicable?(persona, state)
        return persona == 'record_owner' if state == 'own'
        return true if %w[any new].include?(state) && persona != 'record_owner'

        persona != 'record_owner'
      end
    end

    # Joatu records in each privacy state, all created by one owner who has blocked the blocked_user persona.
    # Community personas are plain platform members here: Joatu is platform scoped, not community scoped.
    class JoatuBase < Base
      def owner_for(_state) = @owner

      def record_for(target, state)
        return self.class::MODEL.constantize.new(creator: @owner.person, platform: world.host) if target == :new

        @records.fetch(state)
      end

      private

      def match_result(actor, state)
        BetterTogether::Joatu::Matchmaker.visible_to?(@records.fetch(state), actor) ? 'allow' : 'deny'
      end

      def build_fixtures
        @owner = world.new_user
        BetterTogether::PersonBlock.create!(blocker: @owner.person, blocked: world.user_for('blocked_user').person,
                                            platform: world.host)
        @records = %w[public community private].to_h do |privacy|
          record = create(self.class::FACTORY, creator: @owner.person, privacy: 'private', platform: world.host)
          [privacy, make_privacy(record, privacy)]
        end
      end
    end

    class JoatuOfferProbe < JoatuBase
      KEY = 'joatu_offer'
      POLICY = 'BetterTogether::Joatu::OfferPolicy'
      MODEL = 'BetterTogether::Joatu::Offer'
      FACTORY = :better_together_joatu_offer
      ACTIONS = {
        'index' => %i[index? class], 'show' => %i[show? subject], 'create' => %i[create? new],
        'update' => %i[update? subject], 'destroy' => %i[destroy? subject],
        'respond_with_request' => %i[respond_with_request? subject], 'scope' => :scope,
        'see_match' => :match
      }.freeze
    end

    class JoatuRequestProbe < JoatuBase
      KEY = 'joatu_request'
      POLICY = 'BetterTogether::Joatu::RequestPolicy'
      MODEL = 'BetterTogether::Joatu::Request'
      FACTORY = :better_together_joatu_request
      ACTIONS = {
        'index' => %i[index? class], 'show' => %i[show? subject], 'create' => %i[create? new],
        'update' => %i[update? subject], 'destroy' => %i[destroy? subject],
        'respond_with_offer' => %i[respond_with_offer? subject], 'scope' => :scope, 'see_match' => :match
      }.freeze
    end

    # Who may call the record pickers. Results are limited separately by each searched model's own
    # policy scope. Community personas belong to a community other than the host community.
    class RecordPickerProbe < Base
      KEY = 'record_picker'
      POLICY = 'BetterTogether::Content::BlockPolicy'
      MODEL = 'BetterTogether::Content::Block'
      ACTIONS = {
        'resource_search' => %i[resource_search? class], 'search_blocks' => %i[search_blocks? class]
      }.freeze

      def owner_for(_state) = world.new_user

      private

      def build_fixtures
        world.join_personas(create(:better_together_community, platform: world.host, privacy: 'public'))
      end
    end

    # Publication records in one community, published at each privacy level or left as a draft. A record's
    # state is set on the record that carries visibility: the publication, or for articles their issue.
    class PublicationBase < Base
      STATES = %w[public community private draft].freeze

      def record_for(target, state)
        return new_record if target == :new

        @records.fetch(state)
      end

      def owner_for(_state) = world.new_user

      # Publication records have no owner and no block relation.
      def applicable?(persona, _state) = persona != 'record_owner'

      private

      def build_fixtures
        @community = create(:better_together_community, creator: world.new_user.person, privacy: 'public')
        world.join_personas(@community)
        @records = STATES.to_h { |state| [state, build_record(state)] }
      end

      def publication_in(state)
        record = create(:better_together_publication, community: @community, platform: world.host)
        apply_state(record, state)
      end

      def apply_state(record, state)
        if state == 'draft'
          record.update_columns(published_at: nil)
          record.reload
        else
          make_privacy(record, state)
        end
      end
    end

    class PublicationProbe < PublicationBase
      KEY = 'publication'
      POLICY = 'BetterTogether::PublicationPolicy'
      MODEL = 'BetterTogether::Publication'
      ACTIONS = {
        'index' => %i[index? class], 'show' => %i[show? subject], 'create' => %i[create? new],
        'update' => %i[update? subject], 'destroy' => %i[destroy? subject], 'download' => %i[download? subject],
        'scope' => :scope
      }.freeze

      private

      def build_record(state) = publication_in(state)

      def new_record
        BetterTogether::Publication.new(community: @community, platform: world.host, privacy: 'public',
                                        published_at: Time.current)
      end
    end

    class PublicationVolumeProbe < PublicationBase
      KEY = 'publication_volume'
      POLICY = 'BetterTogether::PublicationVolumePolicy'
      MODEL = 'BetterTogether::PublicationVolume'
      ACTIONS = PublicationProbe::ACTIONS

      private

      def build_record(state)
        create(:better_together_publication_volume, publication: publication_in(state))
      end

      def new_record
        BetterTogether::PublicationVolume.new(publication: @records.fetch('public').publication, platform: world.host)
      end
    end

    class PublicationIssueProbe < PublicationBase
      KEY = 'publication_issue'
      POLICY = 'BetterTogether::PublicationIssuePolicy'
      MODEL = 'BetterTogether::PublicationIssue'
      ACTIONS = PublicationProbe::ACTIONS

      private

      def build_record(state)
        volume = create(:better_together_publication_volume, publication: publication_in('public'))
        apply_state(create(:better_together_publication_issue, volume:), state)
      end

      def new_record
        BetterTogether::PublicationIssue.new(volume: @records.fetch('public').volume, platform: world.host,
                                             privacy: 'public', published_at: Time.current)
      end
    end

    class PublicationArticleProbe < PublicationBase
      KEY = 'publication_article'
      POLICY = 'BetterTogether::PublicationArticlePolicy'
      MODEL = 'BetterTogether::PublicationArticle'
      ACTIONS = PublicationProbe::ACTIONS

      private

      def build_record(state)
        volume = create(:better_together_publication_volume, publication: publication_in('public'))
        issue = apply_state(create(:better_together_publication_issue, volume:), state)
        create(:better_together_publication_article, issue:)
      end

      def new_record
        BetterTogether::PublicationArticle.new(issue: @records.fetch('public').issue, platform: world.host)
      end
    end

    class PublicationIssuePageProbe < PublicationBase
      KEY = 'publication_issue_page'
      POLICY = 'BetterTogether::PublicationIssuePagePolicy'
      MODEL = 'BetterTogether::PublicationIssuePage'
      ACTIONS = PublicationProbe::ACTIONS

      private

      def build_record(state)
        volume = create(:better_together_publication_volume, publication: publication_in('public'))
        issue = apply_state(create(:better_together_publication_issue, volume:), state)
        create(:better_together_publication_issue_page, issue:)
      end

      def new_record
        BetterTogether::PublicationIssuePage.new(issue: @records.fetch('public').issue, platform: world.host)
      end
    end

    # Hosted tenant platforms in each privacy state. Persona users hold their roles on the host platform,
    # so the standing roles here are the host operators; a tenant's own steward is covered by the policy spec.
    class PlatformProbe < Base
      KEY = 'platform'
      POLICY = 'BetterTogether::PlatformPolicy'
      MODEL = 'BetterTogether::Platform'
      ACTIONS = {
        'index' => %i[index? class], 'show' => %i[show? subject], 'create' => %i[create? new],
        'update' => %i[update? subject], 'destroy' => %i[destroy? subject],
        'export_seed' => %i[export_seed? subject], 'scope' => :scope
      }.freeze

      def record_for(target, state)
        return BetterTogether::HostedPlatform.new if target == :new

        @platforms.fetch(state)
      end

      def owner_for(_state) = world.new_user

      # Platforms have no owner and no block relation, so those personas never occur.
      def applicable?(persona, _state) = %w[record_owner blocked_user].exclude?(persona)

      # Community personas are members of the tenant's own community, using users separate from the community
      # probes so a tenant membership never changes what the community fixtures see.
      def actor_for(persona, _state)
        @tenant_members.fetch(persona) { world.user_for(persona) }
      end

      private

      # A tenant's community takes the tenant's own copy of each default role.
      def join_tenant_members(platform)
        World::COMMUNITY_ROLES.each do |persona, identifier|
          role = BetterTogether::Role.find_default(identifier, platform:)
          BetterTogether::PersonCommunityMembership.create!(joinable: platform.community, member: @tenant_members.fetch(persona).person,
                                                            role:, status: 'active')
        end
      end

      def build_fixtures
        @tenant_members = World::COMMUNITY_ROLES.keys.to_h { |persona| [persona, world.new_user] }
        @platforms = %w[public community private].to_h do |privacy|
          platform = create(:better_together_platform, type: 'BetterTogether::HostedPlatform', privacy: 'private')
          Current.platform = world.host
          join_tenant_members(platform)
          [privacy, make_privacy(platform, privacy)]
        end
      end
    end

    # One file in each privacy state from the same uploader, and one private file with no uploader.
    class UploadProbe < Base
      KEY = 'upload'
      POLICY = 'BetterTogether::UploadPolicy'
      MODEL = 'BetterTogether::Upload'
      ACTIONS = {
        'index' => %i[index? class], 'show' => %i[show? subject], 'create' => %i[create? new],
        'update' => %i[update? subject], 'destroy' => %i[destroy? subject],
        'download' => %i[download? subject], 'scope' => :scope, 'selectable' => :selectable
      }.freeze

      def record_for(target, state)
        return BetterTogether::Upload.new if target == :new

        @uploads.fetch(state).reload
      end

      # A private host or host community caps every file below public, so both are public while files are probed.
      def evaluate(action, persona, state)
        wrappers = [world.host, world.host.community]
        was = wrappers.map(&:privacy)
        wrappers.each { |wrapper| wrapper.update_columns(privacy: 'public') }
        super
      ensure
        wrappers.zip(was).each { |wrapper, privacy| wrapper.update_columns(privacy:) }
      end

      def owner_for(_state) = @owner

      def applicable?(persona, state)
        return false if state == 'unowned' && persona == 'record_owner'

        super
      end

      private

      def policy_result(actor, spec, state)
        return super unless spec == :selectable

        resolved = policy_class::SelectableScope.new(actor, model_class).resolve
        resolved.where(id: record_for(:subject, state).id).exists? ? 'allow' : 'deny'
      end

      def build_fixtures
        @owner = world.new_user
        @uploads = %w[public community private].to_h { |privacy| [privacy, upload_for(@owner.person, privacy)] }
        @uploads['unowned'] = upload_for(nil, 'private')
      end

      def upload_for(creator, privacy)
        upload = build(:better_together_upload, creator:, privacy: 'private')
        upload.file.attach(io: StringIO.new('file body'), filename: 'file.txt', content_type: 'text/plain')
        upload.save!
        BetterTogether::Upload.where(id: upload.id).update_all(privacy:)
        upload.reload
      end
    end

    # One category of the platform under test.
    class CategoryProbe < Base
      KEY = 'category'
      POLICY = 'BetterTogether::CategoryPolicy'
      MODEL = 'BetterTogether::Category'
      ACTIONS = {
        'index' => %i[index? class], 'show' => %i[show? subject], 'create' => %i[create? new],
        'update' => %i[update? subject], 'scope' => :scope
      }.freeze

      def record_for(target, _state)
        return BetterTogether::Category.new if target == :new

        @category
      end

      def owner_for(_state) = nil

      def applicable?(persona, _state) = %w[record_owner blocked_user].exclude?(persona)

      private

      def build_fixtures
        @category = create(:category, platform: BetterTogether::Platform.find_by!(host: true))
      end
    end

    # The contact detail of a public person and of a private person.
    class ContactDetailProbe < Base
      KEY = 'contact_detail'
      POLICY = 'BetterTogether::ContactDetailPolicy'
      MODEL = 'BetterTogether::ContactDetail'
      ACTIONS = {
        'show' => %i[show? subject], 'create' => %i[create? new], 'update' => %i[update? subject],
        'destroy' => %i[destroy? subject], 'scope' => :scope
      }.freeze

      def record_for(target, state)
        return BetterTogether::ContactDetail.new(contactable: @details.fetch(state).contactable) if target == :new

        @details.fetch(state)
      end

      def owner_for(state) = @owners.fetch(state)

      def applicable?(persona, state)
        return false if state == 'unclaimed' && persona == 'record_owner'

        super
      end

      private

      def build_fixtures
        @owners = %w[public private].to_h do |privacy|
          user = world.new_user
          make_privacy(user.person, privacy)
          [privacy, user]
        end
        @details = @owners.transform_values { |user| user.person.contact_detail }
        unclaimed = make_privacy(create(:better_together_person), 'public')
        @details['unclaimed'] = unclaimed.contact_detail.reload
      end
    end

    # Posts and replies need actors who have accepted the content publishing agreement, so these probes keep
    # their own persona users instead of changing the shared ones. The record owner blocks blocked_user.
    class PublishingProbe < Base
      POST_PRIVACIES = %w[public community private].freeze

      def owner_for(_state) = @owner

      private

      def actor_for(persona, state)
        return owner_for(state) if persona == 'record_owner'

        @actors.fetch(persona) { world.user_for(persona) }
      end

      def build_actors
        @community = create(:better_together_community, creator: world.new_user.person, privacy: 'private')
        make_privacy(@community, 'public')
        @owner = publisher('community_contributor')
        @actors = %w[signed_in_non_member blocked_user].to_h { |persona| [persona, publisher] }
        World::COMMUNITY_ROLES.each { |persona, role| @actors[persona] = publisher(role) }
        %w[platform_manager platform_steward].each { |role| @actors[role] = platform_publisher(role) }
        BetterTogether::PersonBlock.create!(blocker: @owner.person, blocked: @actors.fetch('blocked_user').person)
      end

      def publisher(community_role = nil)
        user = world.new_user
        world.join(@community, user.person, community_role) if community_role
        accept_publishing_agreement(user.person)
        user
      end

      def platform_publisher(role_identifier)
        user = publisher
        role = BetterTogether::Role.find_default(role_identifier, platform: world.host)
        world.host.person_platform_memberships.create!(member: user.person, role:, status: 'active')
        user
      end

      def accept_publishing_agreement(person)
        agreement = BetterTogether::Agreement.find_or_create_by!(
          identifier: BetterTogether::PublicVisibilityGate::AGREEMENT_IDENTIFIER
        )
        BetterTogether::AgreementParticipant.find_or_create_by!(agreement:, participant: person) { |p| p.accepted_at = Time.current }
      end

      def build_post(privacy, published: true)
        post = create(:better_together_post, author: @owner.person, creator_id: @owner.person.id, community: @community,
                                             published_at: published ? 1.day.ago : nil)
        make_privacy(post, privacy)
      end
    end

    # Posts in a public community, one per privacy level plus an unpublished draft.
    class PostProbe < PublishingProbe
      KEY = 'post'
      POLICY = 'BetterTogether::PostPolicy'
      MODEL = 'BetterTogether::Post'
      ACTIONS = {
        'index' => %i[index? class], 'show' => %i[show? subject], 'create' => %i[create? new],
        'update' => %i[update? subject], 'destroy' => %i[destroy? subject], 'scope' => :scope
      }.freeze

      def record_for(target, state)
        return BetterTogether::Post.new(community: @community, platform: world.host) if target == :new

        @posts.fetch(state)
      end

      private

      def build_fixtures
        build_actors
        @posts = POST_PRIVACIES.to_h { |privacy| [privacy, build_post(privacy)] }
        @posts['draft'] = build_post('public', published: false)
      end
    end

    # The owner's replies on published posts at each privacy level. The state is the post's privacy.
    class CommentProbe < PublishingProbe
      KEY = 'comment'
      POLICY = 'BetterTogether::CommentPolicy'
      MODEL = 'BetterTogether::Comment'
      ACTIONS = {
        'show' => %i[show? subject], 'create' => %i[create? new], 'destroy' => %i[destroy? subject], 'scope' => :scope
      }.freeze

      def record_for(target, state)
        comment = @comments.fetch(state)
        return comment unless target == :new

        BetterTogether::Comment.new(commentable: comment.commentable, platform: world.host, content: 'A reply')
      end

      private

      def build_fixtures
        build_actors
        @comments = POST_PRIVACIES.to_h do |privacy|
          post = build_post(privacy)
          [privacy, BetterTogether::Comment.create!(commentable: post, creator: @owner.person, content: 'First reply',
                                                    platform: world.host)]
        end
      end
    end

    # One member's application on the host platform, with developer settings switched on and off.
    class OauthApplicationProbe < Base
      KEY = 'oauth_application'
      POLICY = 'BetterTogether::OauthApplicationPolicy'
      MODEL = 'BetterTogether::OauthApplication'
      ACTIONS = {
        'index' => %i[index? class], 'show' => %i[show? subject], 'create' => %i[create? new],
        'update' => %i[update? subject], 'destroy' => %i[destroy? subject], 'scope' => :scope
      }.freeze
      ROLLOUTS = { 'settings_on' => 'stable', 'settings_off' => 'off' }.freeze

      def record_for(target, _state)
        return BetterTogether::OauthApplication.new(platform: world.host) if target == :new

        @application
      end

      def owner_for(_state) = @owner

      def applicable?(persona, _state) = persona != 'blocked_user'

      private

      def policy_result(actor, spec, state)
        with_rollout(state) { super }
      end

      def scope_result(actor, state)
        with_rollout(state) { super }
      end

      def with_rollout(state)
        previous = world.host.feature_gate_rollouts
        world.host.update!(feature_gate_rollouts: previous.to_h.merge('developer_settings' => ROLLOUTS.fetch(state)))
        ::Current.platform = world.host
        yield
      ensure
        world.host.update!(feature_gate_rollouts: previous)
      end

      def build_fixtures
        @owner = world.new_user
        @application = create(:better_together_oauth_application, owner: @owner.person, platform: world.host)
      end
    end
  end
end
# rubocop:enable Metrics/AbcSize, Metrics/ClassLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Layout/LineLength, Style/MultilineBlockChain, Metrics/MethodLength
