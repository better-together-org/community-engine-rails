# frozen_string_literal: true

# rubocop:disable Metrics/AbcSize, Metrics/ClassLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Layout/LineLength, Style/MultilineBlockChain, Metrics/MethodLength

module AccessContractProbe
  # One probe per contract resource. Each declares its actions, builds its fixture
  # records, and says which persona and state pairs can occur together.
  module Resources
    def self.build(world)
      [CommunityProbe, MembershipProbe, InvitationProbe, PersonProbe, BlockProbe, ContactDetailProbe,
       JoatuOfferProbe, JoatuRequestProbe, PlatformProbe, SigningKeyProbe, UploadProbe, SignInProbe,
       SecondFactorProbe, OauthApplicationProbe,
       MfaResetRequestProbe]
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
        'show_identity' => %i[show_identity? subject],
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

    # A signing key of the host platform and one of a hosted tenant.
    class SigningKeyProbe < Base
      KEY = 'oidc_signing_key'
      POLICY = 'BetterTogether::OidcSigningKeyPolicy'
      MODEL = 'BetterTogether::OidcSigningKey'
      ACTIONS = { 'index' => %i[index? subject], 'rotate' => %i[rotate? subject] }.freeze

      def record_for(_target, state) = @keys.fetch(state)

      def owner_for(_state) = world.new_user

      # Keys have no owner and no block relation, so those personas never occur.
      def applicable?(persona, _state) = %w[record_owner blocked_user].exclude?(persona)

      private

      def build_fixtures
        tenant = create(:better_together_platform, type: 'BetterTogether::HostedPlatform')
        @keys = { 'host_platform' => world.host, 'other_platform' => tenant }
                .transform_values { |platform| BetterTogether::OidcSigningKey.new(platform:) }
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

    # Signing in to an open client and to one limited to a community, both on a platform with the provider on.
    class SignInProbe < Base
      KEY = 'oidc_sign_in'
      POLICY = 'BetterTogether::OidcSignInPolicy'
      MODEL = 'BetterTogether::OauthApplication'
      ACTIONS = { 'sign_in' => %i[sign_in? subject] }.freeze

      def record_for(_target, state) = @clients.fetch(state)

      def owner_for(_state) = world.new_user

      def applicable?(persona, _state) = %w[record_owner blocked_user].exclude?(persona)

      private

      # Every persona has accepted the required agreements, so the cells show the other rules.
      def actor_for(persona, state)
        super.tap { |user| accept_agreements(user&.person) }
      end

      def policy_result(actor, spec, state)
        world.host.update!(identity_provider_enabled: true) unless world.host.identity_provider_enabled
        previous = ::Current.platform
        ::Current.platform = world.host
        super
      ensure
        ::Current.platform = previous
      end

      def accept_agreements(person)
        return unless person

        BetterTogether::ChecksRequiredAgreements.unaccepted_required_agreements(person).each do |agreement|
          create(:better_together_agreement_participant, agreement:, participant: person, person:,
                                                         accepted_at: Time.current)
        end
      end

      def build_fixtures
        community = create(:better_together_community, creator: world.new_user.person, privacy: 'private')
        world.join_personas(community)
        @clients = { 'open_client' => nil, 'community_client' => community.id }.transform_values do |community_id|
          BetterTogether::OauthApplication.new(platform: world.host, community_id:, scopes: 'openid')
        end
      end
    end

    # One person's second factor, reached by that person and by everyone else.
    class SecondFactorProbe < Base
      KEY = 'second_factor'
      POLICY = 'BetterTogether::SecondFactorPolicy'
      MODEL = 'BetterTogether::User'
      ACTIONS = { 'manage' => %i[manage? subject] }.freeze

      def record_for(_target, _state) = @owner

      def owner_for(_state) = @owner

      private

      def build_fixtures
        @owner = world.new_user
      end

      def applicable?(persona, state)
        return false if persona == 'blocked_user'

        (persona == 'record_owner') == (state == 'own')
      end
    end

    # A request to reset one member's factor, on the host platform and on another one.
    class MfaResetRequestProbe < Base
      KEY = 'mfa_reset_request'
      POLICY = 'BetterTogether::MfaResetRequestPolicy'
      MODEL = 'BetterTogether::MfaResetRequest'
      ACTIONS = { 'index' => %i[index? subject], 'create' => %i[create? subject], 'cancel' => %i[cancel? subject] }.freeze

      def record_for(_target, state) = @requests.fetch(state)

      def owner_for(_state) = @owner

      def applicable?(persona, _state) = persona != 'blocked_user'

      private

      def build_fixtures
        @owner = world.new_user
        other = create(:better_together_platform)
        @requests = { 'host_platform' => world.host, 'other_platform' => other }.transform_values do |platform|
          BetterTogether::MfaResetRequest.new(platform:, subject: @owner.person)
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
