# frozen_string_literal: true

require 'rails_helper'

# MF-4: someone locked out gets a safeguarded reset that they can cancel.
RSpec.describe 'Resetting a lost second factor', :no_auth do
  include ActiveJob::TestHelper

  let(:locale) { I18n.default_locale }
  let(:password) { 'SecureTest123!@#' }
  let(:host) { BetterTogether::Platform.find_by(host: true) }
  let(:manager) { create(:user, :confirmed, :platform_manager, password:) }
  let(:member) do
    create(:user, :confirmed, password:).tap do |user|
      create(:better_together_person_platform_membership, member: user.person, joinable: host, status: 'active')
      enrol(user)
    end
  end
  let(:resets_path) { better_together.platform_second_factor_resets_path(host, locale:) }

  def enrol(user)
    user.start_second_factor_enrolment!
    user.confirm_second_factor!(ROTP::TOTP.new(user.otp_secret).at(Time.current))
  end

  def ask_for_reset(email: member.email, identity_check: 'Met in person.')
    post resets_path, params: { email:, identity_check: }
  end

  def reset
    BetterTogether::MfaResetRequest.last
  end

  context 'when a manager asks' do
    before { login(manager.email, password) }

    it 'records the request, emails the person and leaves the factor on until the hold passes', :aggregate_failures do
      expect { perform_enqueued_jobs(only: ActionMailer::MailDeliveryJob) { ask_for_reset } }
        .to change(BetterTogether::MfaResetRequest, :count).by(1)

      expect(reset).to have_attributes(subject: member.person, requested_by: manager.person, status: 'pending',
                                       identity_check: 'Met in person.')
      expect(reset.execute_after).to be_within(1.minute).of(72.hours.from_now)
      expect(ActionMailer::Base.deliveries.last.to).to eq([member.email])
      reset.complete!
      expect(member.reload).to be_second_factor
    end

    it 'turns the factor off once the hold has passed', :aggregate_failures do
      ask_for_reset

      travel(73.hours) { BetterTogether::MfaResetJob.perform_now(reset.id) }

      expect(member.reload).not_to be_second_factor
      expect(reset.reload).to be_completed
    end

    it 'does nothing if the person set a factor up again in the meantime', :aggregate_failures do
      ask_for_reset
      travel(1.hour) do
        member.reload.remove_second_factor!
        enrol(member)
      end

      travel(73.hours) { reset.complete! }

      expect(member.reload).to be_second_factor
      expect(reset.reload).to be_cancelled
    end

    it 'does nothing if the requester no longer manages the platform', :aggregate_failures do
      ask_for_reset
      BetterTogether::PersonPlatformMembership.where(member: manager.person).destroy_all

      travel(73.hours) { BetterTogether::MfaResetRequest.find(reset.id).complete! }

      expect(member.reload).to be_second_factor
      expect(reset.reload).to be_cancelled
    end

    it 'is cancelled when the person gives a code from their factor', :aggregate_failures do
      ask_for_reset

      travel(1.hour) { member.reload.verify_second_factor!(ROTP::TOTP.new(member.otp_secret).at(Time.current)) }

      expect(reset.reload).to have_attributes(status: 'cancelled', cancelled_by: member.person)
    end

    it 'keeps waiting after a wrong code' do
      ask_for_reset

      member.reload.verify_second_factor!('not-a-code')

      expect(reset.reload).to be_pending
    end

    it 'is cancelled when the person changes their password', :aggregate_failures do
      ask_for_reset

      member.reload.update!(password: 'AnotherSecure456!@#', password_confirmation: 'AnotherSecure456!@#')

      expect(reset.reload).to have_attributes(status: 'cancelled', cancelled_by: member.person)
    end

    it 'does not find an account that belongs to another platform' do
      member.update_columns(platform_id: create(:better_together_platform).id)

      expect { ask_for_reset }.not_to change(BetterTogether::MfaResetRequest, :count)
    end

    it 'needs a note of how identity was checked' do
      expect { ask_for_reset(identity_check: '') }.not_to change(BetterTogether::MfaResetRequest, :count)
    end

    it 'gives one answer for an unknown address and a member without a factor', :aggregate_failures do
      plain = create(:user, :confirmed)
      create(:better_together_person_platform_membership, member: plain.person, joinable: host, status: 'active')

      answers = ['nobody@example.test', plain.email].map do |email|
        ask_for_reset(email:)
        [response.status, parsed_response.at_css('#second-factor-reset-errors')&.text&.squish]
      end

      expect(answers.uniq.size).to eq(1)
      expect(answers.first.first).to eq(422)
    end

    it 'refuses a reset of their own factor' do
      enrol(manager)

      expect { ask_for_reset(email: manager.email) }.not_to change(BetterTogether::MfaResetRequest, :count)
    end

    it 'can stop a waiting reset', :aggregate_failures do
      ask_for_reset

      delete better_together.platform_second_factor_reset_path(host, reset, locale:)

      expect(reset.reload).to have_attributes(status: 'cancelled', cancelled_by: manager.person)
    end
  end

  it 'is closed to members' do
    plain = create(:user, :confirmed, password:)
    login(plain.email, password)
    get resets_path

    expect(response).not_to have_http_status(:ok)
  end

  describe 'the link in the email' do
    let!(:request_record) do
      create(:better_together_mfa_reset_request, platform: host, subject: member.person, requested_by: manager.person)
    end
    let(:page_path) { better_together.second_factor_reset_cancellation_path(locale:) }

    it 'shows a page signed out, on a private platform, without changing anything', :aggregate_failures do
      host.update!(privacy: 'private')

      get page_path, params: { token: request_record.cancel_token }

      expect(response).to have_http_status(:ok)
      expect(request_record.reload).to be_pending
    ensure
      host.update!(privacy: 'public')
    end

    it 'cancels the reset when confirmed', :aggregate_failures do
      post page_path, params: { token: request_record.cancel_token }

      expect(request_record.reload).to have_attributes(status: 'cancelled', cancelled_by: member.person)
    end

    it 'still works when the job is late', :aggregate_failures do
      token = request_record.cancel_token

      travel(30.days) { post page_path, params: { token: } }

      expect(request_record.reload).to be_cancelled
    end

    it 'refuses a token that was altered', :aggregate_failures do
      post page_path, params: { token: "#{request_record.cancel_token}x" }

      expect(response).to redirect_to(better_together.new_user_session_path(locale:))
      expect(request_record.reload).to be_pending
    end
  end

  it 'does nothing if the person came to manage a platform during the hold', :aggregate_failures do
    other = create(:better_together_platform)
    role = create(:better_together_role, :platform_role, platform: host)
    role.assign_resource_permissions(['manage_platform'])
    tenant_manager = create(:user, :confirmed)
    tenant_role = create(:better_together_role, :platform_role, platform: other)
    tenant_role.assign_resource_permissions(['manage_platform'])
    create(:better_together_person_platform_membership, member: tenant_manager.person, joinable: other,
                                                        role: tenant_role, status: 'active')
    create(:better_together_person_platform_membership, member: member.person, joinable: other, status: 'active')
    record = create(:better_together_mfa_reset_request, platform: other, subject: member.person,
                                                        requested_by: tenant_manager.person)
    create(:better_together_person_platform_membership, member: member.person, joinable: host, role:, status: 'active')

    travel(73.hours) { BetterTogether::MfaResetRequest.find(record.id).complete! }

    expect(member.reload).to be_second_factor
    expect(record.reload).to be_cancelled
  end

  it 'says nothing about a reset waiting on another platform', :aggregate_failures do
    create(:better_together_mfa_reset_request, platform: host, subject: member.person, requested_by: manager.person)
    other = create(:better_together_platform)
    attributes = { platform: other, subject: member.person, requested_by: manager.person, identity_check: 'Call.' }

    outsider = BetterTogether::MfaResetRequest.new(attributes).tap(&:validate)
    create(:better_together_person_platform_membership, member: member.person, joinable: other, status: 'active')
    shared = BetterTogether::MfaResetRequest.new(attributes).tap(&:validate)

    [outsider, shared].each { |record| expect(record.errors.map(&:type)).to eq([:not_eligible]) }
  end

  # Accounts are shared between platforms.
  it 'leaves a platform manager to the host platform’s managers' do
    other = create(:better_together_platform)
    tenant_manager = create(:user, :confirmed)
    role = create(:better_together_role, :platform_role, platform: other)
    role.assign_resource_permissions(['manage_platform'])
    [tenant_manager, manager].each do |user|
      create(:better_together_person_platform_membership, member: user.person, joinable: other, role:, status: 'active')
    end
    enrol(manager)

    record = BetterTogether::MfaResetRequest.new(platform: other, subject: manager.person,
                                                 requested_by: tenant_manager.person, identity_check: 'Call.')

    expect(record).not_to be_valid
  end
end
