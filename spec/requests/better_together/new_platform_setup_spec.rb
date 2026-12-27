# frozen_string_literal: true

require 'rails_helper'

# Kickoff and step-continuation both reuse PlatformPolicy#create?/#update?, whose
# can_manage_platform_settings? has a global manage_platform fallback — so the
# :as_platform_manager host-platform steward is authorized for every action here
# without any extra per-draft-platform membership grant.
RSpec.describe 'BetterTogether::NewPlatformSetup', :as_platform_manager do
  let(:locale) { I18n.default_locale }

  let!(:platform_steward_role) do
    BetterTogether::Role.find_or_create_by(identifier: 'platform_steward') do |role|
      role.name = 'Platform Steward'
      role.resource_type = 'BetterTogether::Platform'
    end
  end
  let!(:governance_role) do
    BetterTogether::Role.find_or_create_by(identifier: 'community_governance_council') do |role|
      role.name = 'Community Governance Council'
      role.resource_type = 'BetterTogether::Community'
    end
  end
  let!(:community_member_role) do
    BetterTogether::Role.find_or_create_by(identifier: 'community_member') do |role|
      role.name = 'Community Member'
      role.resource_type = 'BetterTogether::Community'
    end
  end

  def start_wizard
    get better_together.new_platform_setup_path(locale:)
    BetterTogether::Platform.order(created_at: :desc).first
  end

  describe 'GET #start' do
    it 'creates a draft platform and its paired wizard' do
      expect { start_wizard }.to change(BetterTogether::Platform, :count).by(1)
                                                                         .and change(BetterTogether::Wizard, :count).by(1)
    end

    it 'redirects to the welcome step for the new draft platform' do
      draft = start_wizard
      expect(response).to redirect_to(
        better_together.new_platform_setup_step_welcome_path(platform_id: draft.to_param, locale:)
      )
    end

    # Nested metadata must explicitly clear the outer :as_platform_manager tag —
    # RSpec metadata is inherited, and setup_authentication_if_needed checks
    # manager tags with higher priority than :as_user, so without this override
    # the "unauthorized" example would silently still authenticate as manager.
    context 'when the current user is not permitted to manage platforms', :as_user, as_platform_manager: false do
      it 'does not create a draft platform' do
        expect { start_wizard }.not_to change(BetterTogether::Platform, :count)
      end

      it 'renders not found' do
        start_wizard
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe 'full happy path through the wizard' do
    let(:draft) { start_wizard }
    let(:platform_suffix) { SecureRandom.hex(6) }
    let(:valid_identity_params) do
      {
        name: "Tenant Platform #{platform_suffix}",
        description: 'A place where neighbors and friends support each other.',
        host_url: "https://tenant-#{platform_suffix}.example.com",
        time_zone: 'UTC',
        privacy: 'private'
      }
    end
    let(:valid_steward_params) do
      {
        email: "steward-#{platform_suffix}@example.com",
        password: '!StrongPass12345?',
        password_confirmation: '!StrongPass12345?',
        person_attributes: {
          identifier: "steward-#{platform_suffix}",
          name: 'New Platform Steward',
          description: 'First steward of this new platform.'
        }
      }
    end

    before do
      draft # kick off the wizard first so it exists before each example body runs
    end

    it 'advances from welcome to platform_identity on locale submission' do
      post better_together.new_platform_setup_step_update_welcome_path(platform_id: draft.to_param, locale:),
           params: { locale: 'en' }
      expect(response).to redirect_to(
        better_together.new_platform_setup_step_platform_identity_path(platform_id: draft.to_param, locale: 'en')
      )
    end

    it 'saves platform identity and advances to the domain step' do
      post better_together.new_platform_setup_step_update_welcome_path(platform_id: draft.to_param, locale:),
           params: { locale: locale.to_s }
      post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
           params: { platform: valid_identity_params }
      draft.reload # the wizard now addresses the platform by its chosen name

      draft.reload
      expect(draft.name).to eq(valid_identity_params[:name])
      expect(draft.host_url).to eq(valid_identity_params[:host_url])
      expect(response).to redirect_to(
        better_together.new_platform_setup_step_domain_path(platform_id: draft.to_param, locale:)
      )
    end

    it 'gives the draft community the chosen name so the site header shows it' do
      post better_together.new_platform_setup_step_update_welcome_path(platform_id: draft.to_param, locale:),
           params: { locale: locale.to_s }
      post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
           params: { platform: valid_identity_params }
      draft.reload # the wizard now addresses the platform by its chosen name

      expect(draft.reload.primary_community.name).to eq(valid_identity_params[:name])
    end

    it 'replaces the placeholder identifier and address slug with ones from the chosen name' do
      post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
           params: { platform: valid_identity_params }
      draft.reload # the wizard now addresses the platform by its chosen name

      platform = BetterTogether::Platform.find(draft.id)
      expected = valid_identity_params[:name].parameterize
      expect(platform.identifier).to eq(expected)
      expect(platform.to_param).to eq(expected)
      expect(platform.primary_community.identifier).to start_with(expected)
      expect(BetterTogether::Wizard.for_platform(platform).first.success_path).to include(expected)
      expect(response.location).to include(expected)
    end

    it 'gives the platform community the privacy chosen for the platform' do
      agreement = BetterTogether::ChecksRequiredAgreements.public_publishing_agreement
      manager = BetterTogether::User.find_by(email: 'manager@example.test').person
      create(:better_together_agreement_participant, agreement:, participant: manager, accepted_at: Time.current)

      post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
           params: { platform: valid_identity_params.merge(privacy: 'public') }

      platform = BetterTogether::Platform.find(draft.id)
      expect([platform.privacy, platform.primary_community.privacy]).to eq(%w[public public])
    end

    it 'keeps identifiers unique when two platforms share a name' do
      create(:better_together_platform, name: valid_identity_params[:name],
                                        identifier: valid_identity_params[:name].parameterize)

      post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
           params: { platform: valid_identity_params }
      draft.reload # the wizard now addresses the platform by its chosen name

      expect(BetterTogether::Platform.find(draft.id).identifier).to eq("#{valid_identity_params[:name].parameterize}-2")
    end

    it 'offers the publishing agreement on the identity step' do
      post better_together.new_platform_setup_step_update_welcome_path(platform_id: draft.to_param, locale:),
           params: { locale: locale.to_s }
      get better_together.new_platform_setup_step_platform_identity_path(platform_id: draft.to_param, locale:)

      agreement = BetterTogether::ChecksRequiredAgreements.public_publishing_agreement
      skip 'no publishing agreement seeded' unless agreement
      expect(response.body).to include(%(data-agreement-identifier="#{agreement.identifier}"))
    end

    it 'skips the domain step without creating an extra domain and advances to steward_account' do
      post better_together.new_platform_setup_step_update_welcome_path(platform_id: draft.to_param, locale:),
           params: { locale: locale.to_s }
      post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
           params: { platform: valid_identity_params }
      draft.reload # the wizard now addresses the platform by its chosen name

      expect do
        post better_together.new_platform_setup_step_create_domain_path(platform_id: draft.to_param, locale:),
             params: { skip_step: '1' }
      end.not_to change(BetterTogether::PlatformDomain, :count)

      expect(response).to redirect_to(
        better_together.new_platform_setup_step_steward_account_path(platform_id: draft.to_param, locale:)
      )
    end

    it 'adds an extra domain when a hostname is submitted and advances to steward_account' do
      post better_together.new_platform_setup_step_update_welcome_path(platform_id: draft.to_param, locale:),
           params: { locale: locale.to_s }
      post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
           params: { platform: valid_identity_params }
      draft.reload # the wizard now addresses the platform by its chosen name

      expect do
        post better_together.new_platform_setup_step_create_domain_path(platform_id: draft.to_param, locale:),
             params: { platform_domain: { hostname: "alias-#{platform_suffix}.example.com" } }
      end.to change(BetterTogether::PlatformDomain, :count).by(1)

      extra_domain = draft.platform_domains.find_by(hostname: "alias-#{platform_suffix}.example.com")
      expect(extra_domain).to be_present
      expect(extra_domain.primary_flag).to be false
      expect(response).to redirect_to(
        better_together.new_platform_setup_step_steward_account_path(platform_id: draft.to_param, locale:)
      )
    end

    it 'creates the steward account and memberships, then advances to review_and_launch' do
      post better_together.new_platform_setup_step_update_welcome_path(platform_id: draft.to_param, locale:),
           params: { locale: locale.to_s }
      post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
           params: { platform: valid_identity_params }
      draft.reload # the wizard now addresses the platform by its chosen name
      post better_together.new_platform_setup_step_create_domain_path(platform_id: draft.to_param, locale:),
           params: { skip_step: '1' }

      expect do
        post better_together.new_platform_setup_step_create_steward_account_path(platform_id: draft.to_param, locale:),
             params: { user: valid_steward_params }
      end.to change(BetterTogether::User, :count).by(1)

      draft.reload
      steward_user = BetterTogether::User.find_by(email: valid_steward_params[:email])
      expect(steward_user).to be_present
      expect(steward_user.person.name).to eq('New Platform Steward')

      platform_membership = draft.person_platform_memberships.find_by(member: steward_user.person)
      expect(platform_membership).to be_present
      expect(platform_membership.role).to have_attributes(identifier: 'platform_steward', platform_id: draft.id)

      primary_community = draft.primary_community
      community_membership = primary_community.person_community_memberships.find_by(member: steward_user.person)
      expect(community_membership).to be_present
      expect(community_membership.role).to have_attributes(identifier: 'community_governance_council', platform_id: draft.id)
      expect(primary_community.creator).to eq(steward_user.person)

      # steward_account isn't the last step, so the wizard isn't complete yet.
      expect(response).to redirect_to(
        better_together.new_platform_setup_step_invite_members_path(platform_id: draft.to_param, locale:)
      )

      post better_together.new_platform_setup_step_create_invite_members_path(platform_id: draft.to_param, locale:),
           params: { skip_step: '1' }

      # invite_members isn't the last step, so the wizard still isn't complete.
      wizard = BetterTogether::Wizard.for_platform(draft)
                                     .find_by(identifier: BetterTogether::NewPlatformSetupWizardBuilder::IDENTIFIER)
      expect(wizard.completed?).to be false
      expect(response).to redirect_to(
        better_together.new_platform_setup_step_storage_path(platform_id: draft.to_param, locale:)
      )
    end
  end

  describe 'invite_members step' do
    let(:draft) { start_wizard }
    let(:platform_suffix) { SecureRandom.hex(6) }
    let(:valid_identity_params) do
      {
        name: "Tenant Platform #{platform_suffix}",
        description: 'A place where neighbors and friends support each other.',
        host_url: "https://tenant-#{platform_suffix}.example.com",
        time_zone: 'UTC',
        privacy: 'private'
      }
    end
    let(:valid_steward_params) do
      {
        email: "steward-#{platform_suffix}@example.com",
        password: '!StrongPass12345?',
        password_confirmation: '!StrongPass12345?',
        person_attributes: {
          identifier: "steward-#{platform_suffix}",
          name: 'New Platform Steward',
          description: 'First steward of this new platform.'
        }
      }
    end
    let(:steward_person) { BetterTogether::User.find_by(email: valid_steward_params[:email]).person }

    before do
      draft
      post better_together.new_platform_setup_step_update_welcome_path(platform_id: draft.to_param, locale:),
           params: { locale: locale.to_s }
      post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
           params: { platform: valid_identity_params }
      draft.reload # the wizard now addresses the platform by its chosen name
      post better_together.new_platform_setup_step_create_domain_path(platform_id: draft.to_param, locale:),
           params: { skip_step: '1' }
      post better_together.new_platform_setup_step_create_steward_account_path(platform_id: draft.to_param, locale:),
           params: { user: valid_steward_params }
    end

    it 'skips invite_members without creating an invitation and advances to storage' do
      expect do
        post better_together.new_platform_setup_step_create_invite_members_path(platform_id: draft.to_param, locale:),
             params: { skip_step: '1' }
      end.not_to change(BetterTogether::PlatformInvitation, :count)

      expect(response).to redirect_to(
        better_together.new_platform_setup_step_storage_path(platform_id: draft.to_param, locale:)
      )
    end

    it 'also treats a blank invitee_email as a skip and advances to storage' do
      expect do
        post better_together.new_platform_setup_step_create_invite_members_path(platform_id: draft.to_param, locale:),
             params: { platform_invitation: { invitee_email: '' } }
      end.not_to change(BetterTogether::PlatformInvitation, :count)

      expect(response).to redirect_to(
        better_together.new_platform_setup_step_storage_path(platform_id: draft.to_param, locale:)
      )
    end

    it 'creates a pending invitation attributed to the new steward and redisplays the step' do
      invitee_email = "member-#{platform_suffix}@example.com"

      expect do
        post better_together.new_platform_setup_step_create_invite_members_path(platform_id: draft.to_param, locale:),
             params: { platform_invitation: { invitee_email: } }
      end.to change(BetterTogether::PlatformInvitation, :count).by(1)

      invitation = draft.invitations.find_by(invitee_email:)
      expect(invitation).to be_present
      expect(invitation.invitable).to eq(draft)
      expect(invitation.inviter).to eq(steward_person)
      expect(invitation.status_pending?).to be true
      expect(invitation.community_role).to have_attributes(identifier: 'community_member', platform_id: draft.id)

      # Redisplays the same step (rather than advancing) so more invitations
      # can be sent before the steward chooses to continue.
      expect(response).to redirect_to(
        better_together.new_platform_setup_step_invite_members_path(platform_id: draft.to_param, locale:)
      )

      wizard = BetterTogether::Wizard.for_platform(draft)
                                     .find_by(identifier: BetterTogether::NewPlatformSetupWizardBuilder::IDENTIFIER)
      expect(wizard.completed?).to be false
    end

    it 'does not create an invitation with an invalid email and re-renders the step' do
      expect do
        post better_together.new_platform_setup_step_create_invite_members_path(platform_id: draft.to_param, locale:),
             params: { platform_invitation: { invitee_email: 'not-an-email' } }
      end.not_to change(BetterTogether::PlatformInvitation, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'does not allow a duplicate invitee_email for the same platform' do
      invitee_email = "member-#{platform_suffix}@example.com"
      post better_together.new_platform_setup_step_create_invite_members_path(platform_id: draft.to_param, locale:),
           params: { platform_invitation: { invitee_email: } }

      expect do
        post better_together.new_platform_setup_step_create_invite_members_path(platform_id: draft.to_param, locale:),
             params: { platform_invitation: { invitee_email: } }
      end.not_to change(BetterTogether::PlatformInvitation, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe 'seed_import step' do
    let(:draft) { start_wizard }
    let(:platform_suffix) { SecureRandom.hex(6) }
    let(:work_dir) { Dir.mktmpdir('wizard-seed') }
    let(:import) { BetterTogether::SeedImport.current_for(draft) }
    let(:archive) { File.join(work_dir, 'packet.tar.gz') }

    let(:steward_params) do
      { email: "steward-#{platform_suffix}@example.com", password: '!StrongPass12345?',
        password_confirmation: '!StrongPass12345?',
        person_attributes: { identifier: "steward-#{platform_suffix}", name: 'New Platform Steward', description: 'First steward.' } }
    end
    let(:build_archive) do
      lambda do |records: nav_records|
        packet_dir = File.join(work_dir, 'src')
        build_packet(packet_dir, id: "import-#{platform_suffix}", records:)
        entries = Dir.glob('**/*', base: packet_dir).select { |f| File.file?(File.join(packet_dir, f)) }
                     .map { |f| [f, File.binread(File.join(packet_dir, f))] }
        tar_gz(archive, entries)
        Rack::Test::UploadedFile.new(archive, 'application/gzip')
      end
    end
    let(:show_step) do
      -> { get better_together.new_platform_setup_step_seed_import_path(platform_id: draft.to_param, locale:) }
    end
    let(:upload) do
      lambda do |packet|
        post better_together.new_platform_setup_step_create_seed_import_path(platform_id: draft.to_param, locale:), params: { packet: }
      end
    end

    before do
      draft
      post better_together.new_platform_setup_step_update_welcome_path(platform_id: draft.to_param, locale:),
           params: { locale: locale.to_s }
      post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
           params: { platform: { name: "Tenant #{platform_suffix}", description: 'A place.',
                                 host_url: "https://tenant-#{platform_suffix}.example.com",
                                 time_zone: 'UTC', privacy: 'private' } }
      draft.reload # the wizard now addresses the platform by its chosen name
      post better_together.new_platform_setup_step_create_domain_path(platform_id: draft.to_param, locale:),
           params: { skip_step: '1' }
      post better_together.new_platform_setup_step_create_steward_account_path(platform_id: draft.to_param, locale:),
           params: { user: steward_params }
      post better_together.new_platform_setup_step_create_invite_members_path(platform_id: draft.to_param, locale:),
           params: { skip_step: '1' }
      post better_together.new_platform_setup_step_create_storage_path(platform_id: draft.to_param, locale:),
           params: { skip_step: '1' }
    end

    after do
      BetterTogether::SeedImport.for_platform(draft).find_each(&:discard_archive!)
      FileUtils.remove_entry(work_dir)
    end

    it 'renders the step with an upload form and a skip button' do
      get better_together.new_platform_setup_step_seed_import_path(platform_id: draft.to_param, locale:)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('seed-import-upload-form', 'new-platform-setup-seed-import-skip-btn')
    end

    it 'skips without staging anything and advances to review_and_launch' do
      post better_together.new_platform_setup_step_create_seed_import_path(platform_id: draft.to_param, locale:),
           params: { skip_step: '1' }

      expect(response).to redirect_to(
        better_together.new_platform_setup_step_review_and_launch_path(platform_id: draft.to_param, locale:)
      )
      expect(import).to be_nil
    end

    it 'stores an upload and checks it in the background, writing nothing', :aggregate_failures do
      expect { upload.call(build_archive.call) }.to have_enqueued_job(BetterTogether::Seeds::PreviewJob)

      expect(response).to redirect_to(better_together.new_platform_setup_step_seed_import_path(platform_id: draft.to_param, locale:))
      expect(import).to be_staged
      show_step.call
      expect(response.body).to include('seed-import-progress')

      expect { BetterTogether::Seeds::PreviewJob.perform_now(import.id) }.not_to change(BetterTogether::NavigationItem, :count)
      show_step.call
      expect(response.body).to include('seed-import-plan', 'new-platform-setup-seed-import-confirm-btn')
    end

    it 'rejects a file that is not a .tar.gz packet', :aggregate_failures do
      file = Rack::Test::UploadedFile.new(StringIO.new('nope'), 'text/plain', original_filename: 'notes.txt')

      post better_together.new_platform_setup_step_create_seed_import_path(platform_id: draft.to_param, locale:),
           params: { packet: file }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include('seed-import-error')
      expect(import).to be_nil
    end

    it 'fails an archive with a traversal path and removes it', :aggregate_failures do
      tar_gz(archive, [['../evil.yml', 'x']])
      upload.call(Rack::Test::UploadedFile.new(archive, 'application/gzip'))

      BetterTogether::Seeds::PreviewJob.perform_now(import.id)

      expect(import.reload).to be_failed
      expect(import.failure_reason).to be_present
      expect(import.storage_key).to be_nil
      show_step.call
      expect(response.body).to include('seed-import-failure-reason')
    end

    it 'queues the import on confirm and the job plants it into this platform only', :aggregate_failures do
      upload.call(build_archive.call)
      BetterTogether::Seeds::PreviewJob.perform_now(import.id)

      expect do
        post better_together.new_platform_setup_step_confirm_seed_import_path(platform_id: draft.to_param, locale:),
             params: { import_id: import&.id }
      end.to have_enqueued_job(BetterTogether::Seeds::PlantJob).with(import.id)

      BetterTogether::Seeds::PlantJob.perform_now(import.id)

      expect(import.reload).to be_completed
      expect(import.storage_key).to be_nil
      expect(import.confirmer).to be_present
      expect(BetterTogether::NavigationItem.where(platform: draft, identifier: 'nav-home')).to exist
    end

    it 'resumes a planting that was cut short, and ignores a finished one', :aggregate_failures do
      upload.call(build_archive.call)
      BetterTogether::Seeds::PreviewJob.perform_now(import.id)
      import.reload.update!(status: 'planting')

      BetterTogether::Seeds::PlantJob.perform_now(import.id)
      expect(import.reload).to be_completed

      expect { BetterTogether::Seeds::PlantJob.perform_now(import.id) }.not_to(change { import.reload.updated_at })
    end

    it 'plants only the bytes that were previewed', :aggregate_failures do
      upload.call(build_archive.call)
      BetterTogether::Seeds::PreviewJob.perform_now(import.id)
      import.reload.update!(status: 'queued', report: import.report.merge('packet_sha256' => 'another-packet'))

      expect { BetterTogether::Seeds::PlantJob.perform_now(import.id) }.not_to change(BetterTogether::NavigationItem, :count)

      expect(import.reload).to be_failed
      expect(import.failure_reason).to include('not the one that was previewed')
    end

    it 'stops downloading a stored packet larger than the one uploaded', :aggregate_failures do
      upload.call(build_archive.call)
      import.update_columns(byte_size: 1)

      BetterTogether::Seeds::PreviewJob.perform_now(import.id)

      expect(import.reload).to be_failed
      expect(import.failure_reason).to include('larger than the one uploaded')
    end

    it 'says why when the stored archive is gone, and never returns silently', :aggregate_failures do
      upload.call(build_archive.call)
      BetterTogether::Seeds::PacketStore.delete(import)

      BetterTogether::Seeds::PreviewJob.perform_now(import.id)

      expect(import.reload).to be_failed
      expect(import.failure_reason).to be_present
    end

    it 'offers a retry for a stalled import and checks it again', :aggregate_failures do
      upload.call(build_archive.call)
      import.update_columns(status: 'planting', updated_at: 2.hours.ago)
      show_step.call
      expect(response.body).to include('new-platform-setup-seed-import-retry-btn')

      expect do
        post better_together.new_platform_setup_step_retry_seed_import_path(platform_id: draft.to_param, locale:),
             params: { import_id: import&.id }
      end.to have_enqueued_job(BetterTogether::Seeds::PreviewJob).with(import.id)
      expect(import.reload).to be_staged
    end

    it 'refuses to confirm a packet that replaced the one on screen', :aggregate_failures do
      upload.call(build_archive.call)
      shown = BetterTogether::SeedImport.current_for(draft)
      BetterTogether::Seeds::PreviewJob.perform_now(shown.id)
      upload.call(build_archive.call) # another tab replaces the preview this one still shows
      BetterTogether::Seeds::PreviewJob.perform_now(import.id)

      expect do
        post better_together.new_platform_setup_step_confirm_seed_import_path(platform_id: draft.to_param, locale:),
             params: { import_id: shown.id }
      end.not_to have_enqueued_job(BetterTogether::Seeds::PlantJob)
    end

    it 'drops the staged archive when the operator moves on without importing', :aggregate_failures do
      upload.call(build_archive.call)
      BetterTogether::Seeds::PreviewJob.perform_now(import.id)

      post better_together.new_platform_setup_step_create_seed_import_path(platform_id: draft.to_param, locale:),
           params: { skip_step: '1' }

      expect(import.reload).to be_cancelled
      expect(import.storage_key).to be_nil
    end

    it 'stays completed when the archive cannot be deleted', :aggregate_failures do
      upload.call(build_archive.call)
      BetterTogether::Seeds::PreviewJob.perform_now(import.id)
      import.reload.update!(status: 'queued')
      allow(BetterTogether::Seeds::PacketStore).to receive(:delete).and_raise(IOError, 'storage timeout')

      BetterTogether::Seeds::PlantJob.perform_now(import.id)

      expect(import.reload).to be_completed
      expect(import.storage_key).to be_present
      allow(BetterTogether::Seeds::PacketStore).to receive(:delete).and_call_original
    end

    it 'keeps the checked packet when upload is pressed with no file', :aggregate_failures do
      upload.call(build_archive.call)
      BetterTogether::Seeds::PreviewJob.perform_now(import.id)

      upload.call(nil)

      expect(response).to have_http_status(:unprocessable_content)
      expect(import.reload).to be_previewed
      expect(import.storage_key).to be_present
    end

    it 'deletes an archive left behind by a finished import on the next upload' do
      left_behind = create(:better_together_seed_import, platform: draft, status: 'cancelled')
      allow(BetterTogether::Seeds::PacketStore).to receive(:delete).and_call_original

      upload.call(build_archive.call)

      expect(left_behind.reload.storage_key).to be_nil
    end

    it 'does not queue anything when nothing is staged' do
      expect do
        post better_together.new_platform_setup_step_confirm_seed_import_path(platform_id: draft.to_param, locale:),
             params: { import_id: import&.id }
      end.not_to have_enqueued_job(BetterTogether::Seeds::PlantJob)
    end

    it 'does not offer to import a packet whose plan has errors', :aggregate_failures do
      orphan = { 'key' => 'orphan', 'refs' => { 'area' => { 'type' => 'navigation_area', 'key' => 'missing' } } }
      upload.call(build_archive.call(records: { navigation_item: [orphan] }))
      BetterTogether::Seeds::PreviewJob.perform_now(import.id)
      show_step.call

      expect(response.body).not_to include('new-platform-setup-seed-import-confirm-btn')
      expect do
        post better_together.new_platform_setup_step_confirm_seed_import_path(platform_id: draft.to_param, locale:),
             params: { import_id: import&.id }
      end.not_to have_enqueued_job(BetterTogether::Seeds::PlantJob)
    end
  end

  describe 'the review_and_launch step' do
    let(:draft) { start_wizard }
    let(:platform_suffix) { SecureRandom.hex(6) }
    let(:valid_identity_params) do
      {
        name: "Tenant Platform #{platform_suffix}",
        description: 'A place where neighbors and friends support each other.',
        host_url: "https://tenant-#{platform_suffix}.example.com",
        time_zone: 'UTC',
        privacy: 'private'
      }
    end
    let(:valid_steward_params) do
      {
        email: "steward-#{platform_suffix}@example.com",
        password: '!StrongPass12345?',
        password_confirmation: '!StrongPass12345?',
        person_attributes: {
          identifier: "steward-#{platform_suffix}",
          name: 'New Platform Steward',
          description: 'First steward of this new platform.'
        }
      }
    end

    before do
      draft
      post better_together.new_platform_setup_step_update_welcome_path(platform_id: draft.to_param, locale:),
           params: { locale: locale.to_s }
      post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
           params: { platform: valid_identity_params }
      draft.reload # the wizard now addresses the platform by its chosen name
      post better_together.new_platform_setup_step_create_domain_path(platform_id: draft.to_param, locale:),
           params: { skip_step: '1' }
      post better_together.new_platform_setup_step_create_steward_account_path(platform_id: draft.to_param, locale:),
           params: { user: valid_steward_params }
      post better_together.new_platform_setup_step_create_invite_members_path(platform_id: draft.to_param, locale:),
           params: { skip_step: '1' }
      post better_together.new_platform_setup_step_create_storage_path(platform_id: draft.to_param, locale:),
           params: { skip_step: '1' }
      post better_together.new_platform_setup_step_create_seed_import_path(platform_id: draft.to_param, locale:),
           params: { skip_step: '1' }
    end

    describe 'GET #review_and_launch' do
      it 'renders the recap with the persisted platform identity, domain, and steward details' do
        get better_together.new_platform_setup_step_review_and_launch_path(platform_id: draft.to_param, locale:)

        draft.reload
        expect(response.body).to include(valid_identity_params[:name])
        expect(response.body).to include(draft.primary_platform_domain.hostname)
        expect(response.body).to include('New Platform Steward')
        expect(response.body).to include(valid_steward_params[:email])
      end

      it 'renders gracefully when there are no invitations' do
        get better_together.new_platform_setup_step_review_and_launch_path(platform_id: draft.to_param, locale:)

        expect(draft.invitations).to be_empty
        expect(response).to have_http_status(:ok)
        expect(response.body).to match(/no additional members/i)
      end
    end

    describe 'POST #launch_platform' do
      it 'completes the wizard and redirects to the success path with the success notice' do
        post better_together.new_platform_setup_step_launch_platform_path(platform_id: draft.to_param, locale:)

        wizard = BetterTogether::Wizard.for_platform(draft)
                                       .find_by(identifier: BetterTogether::NewPlatformSetupWizardBuilder::IDENTIFIER)
        expect(wizard.completed?).to be true
        expect(response).to redirect_to(better_together.platform_path(draft, locale:))
        follow_redirect!
        expect(flash[:notice]).to eq(
          I18n.t('better_together.new_platform_setup_steps.success_message', locale:)
        )
      end
    end
  end

  describe 'validation failures' do
    let(:draft) { start_wizard }

    before do
      draft
      post better_together.new_platform_setup_step_update_welcome_path(platform_id: draft.to_param, locale:),
           params: { locale: locale.to_s }
    end

    context 'platform_identity with invalid parameters' do
      let(:invalid_identity_params) do
        {
          name: '',
          description: '',
          host_url: '',
          time_zone: 'UTC',
          privacy: 'private'
        }
      end

      before do
        post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
             params: { platform: invalid_identity_params }
        draft.reload # the wizard now addresses the platform by its chosen name
      end

      it 'does not update the draft platform name' do
        expect(draft.reload.name).not_to eq('')
      end

      it 'renders the platform_identity template with an error status' do
        expect(response).to have_http_status(:unprocessable_content)
      end

      it 'displays validation errors' do
        expect(response.body).to match(/error|invalid|please/i)
      end

      it 'sets flash alert' do
        expect(flash.now[:alert]).to be_present
      end
    end

    context 'domain with invalid parameters' do
      let(:valid_identity_params) do
        {
          name: "Tenant Platform #{SecureRandom.hex(6)}",
          description: 'A place where neighbors and friends support each other.',
          host_url: "https://tenant-#{SecureRandom.hex(6)}.example.com",
          time_zone: 'UTC',
          privacy: 'private'
        }
      end

      before do
        post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
             params: { platform: valid_identity_params }
        draft.reload # the wizard now addresses the platform by its chosen name
      end

      it 'does not create a duplicate domain' do
        draft.reload
        duplicate_hostname = draft.primary_platform_domain.hostname

        expect do
          post better_together.new_platform_setup_step_create_domain_path(platform_id: draft.to_param, locale:),
               params: { platform_domain: { hostname: duplicate_hostname } }
        end.not_to change(BetterTogether::PlatformDomain, :count)
      end

      it 'renders the domain template with an error status' do
        draft.reload
        duplicate_hostname = draft.primary_platform_domain.hostname

        post better_together.new_platform_setup_step_create_domain_path(platform_id: draft.to_param, locale:),
             params: { platform_domain: { hostname: duplicate_hostname } }
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context 'steward_account with invalid parameters' do
      let(:valid_identity_params) do
        {
          name: "Tenant Platform #{SecureRandom.hex(6)}",
          description: 'A place where neighbors and friends support each other.',
          host_url: "https://tenant-#{SecureRandom.hex(6)}.example.com",
          time_zone: 'UTC',
          privacy: 'private'
        }
      end
      let(:invalid_steward_params) do
        {
          email: 'not-an-email',
          password: 'short',
          password_confirmation: 'different',
          person_attributes: {
            identifier: '',
            name: '',
            description: ''
          }
        }
      end

      before do
        post better_together.new_platform_setup_step_create_platform_identity_path(platform_id: draft.to_param, locale:),
             params: { platform: valid_identity_params }
        draft.reload # the wizard now addresses the platform by its chosen name
      end

      it 'does not create a user' do
        expect do
          post better_together.new_platform_setup_step_create_steward_account_path(platform_id: draft.to_param, locale:),
               params: { user: invalid_steward_params }
        end.not_to change(BetterTogether::User, :count)
      end

      it 'renders the steward_account template with an error status' do
        post better_together.new_platform_setup_step_create_steward_account_path(platform_id: draft.to_param, locale:),
             params: { user: invalid_steward_params }
        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end

  describe 'already-completed guard' do
    let(:draft) { start_wizard }

    before do
      wizard = BetterTogether::Wizard.for_platform(draft)
                                     .find_by(identifier: BetterTogether::NewPlatformSetupWizardBuilder::IDENTIFIER)
      wizard.update!(current_completions: 1, first_completed_at: Time.current, last_completed_at: Time.current)
    end

    it 'rejects a GET to a step with the wizard-outcome success redirect' do
      # determine_wizard_outcome (inherited, not skipped for GET actions) intercepts
      # the completed case before the controller's own ensure_wizard_incomplete guard
      # ever runs — it redirects to the wizard's stored success_path with a notice.
      get better_together.new_platform_setup_step_welcome_path(platform_id: draft.to_param, locale:)
      expect(response).to redirect_to(better_together.platform_path(draft, locale:))
      follow_redirect!
      expect(flash[:notice]).to be_present
    end

    it 'rejects a POST to a step with the already_completed alert' do
      # update_welcome/create_platform_identity/create_steward_account all skip
      # determine_wizard_outcome, so ensure_wizard_incomplete is the guard that
      # actually fires here — mirrors SetupWizardStepsController's own precedent.
      post better_together.new_platform_setup_step_update_welcome_path(platform_id: draft.to_param, locale:),
           params: { locale: locale.to_s }
      expect(response).to redirect_to(better_together.platform_path(draft, locale:))
      follow_redirect!
      expect(flash[:alert]).to eq(
        I18n.t('better_together.new_platform_setup_steps.already_completed', locale:)
      )
    end
  end
end
