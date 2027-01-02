# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Inviting a person by id', :as_user do
  let(:locale) { I18n.default_locale }
  let(:creator) { BetterTogether::User.find_by(email: 'user@example.test').person }
  let(:community) { create(:better_together_community, creator:) }

  before { make_community_organizer(creator.user, community) }

  def invite(person)
    post better_together.community_invitations_path(locale:, community_id: community.slug),
         params: { invitation: { invitee_id: person.id } }, as: :turbo_stream
  end

  it 'invites a person the organizer may see' do
    visible = create(:better_together_user, :confirmed).person
    visible.update_columns(privacy: 'public') # rubocop:disable Rails/SkipsModelValidations

    expect { invite(visible) }.to change(BetterTogether::Invitation.where(invitee: visible), :count).by(1)
  end

  it 'refuses a person the organizer may not see, without naming them', :aggregate_failures do
    hidden = create(:better_together_user, :confirmed).person
    hidden.update_columns(privacy: 'private') # rubocop:disable Rails/SkipsModelValidations

    expect { invite(hidden) }.not_to change(BetterTogether::Invitation, :count)
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(hidden.name)
  end
end
