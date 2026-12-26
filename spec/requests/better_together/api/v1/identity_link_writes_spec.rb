# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'API writes cannot attribute a record to someone else', :skip_host_setup do
  let(:owner) { create(:better_together_user, :confirmed) }
  let(:headers) { api_auth_headers(owner) }
  let(:other) { create(:better_together_user, :confirmed).person }

  before { configure_host_platform }

  def linked_to(person)
    { creator: { data: { type: 'people', id: person.id } } }
  end

  def update_creator(type, record, person)
    patch "/api/v1/#{type}/#{record.id}",
          params: { data: { type:, id: record.id, relationships: linked_to(person) } }.to_json, headers: headers
  end

  %w[events pages communities].each do |type|
    it "does not let the owner of #{type} hand them to someone else", :aggregate_failures do
      record = create("better_together_#{type.singularize}", creator: owner.person, privacy: 'public')

      update_creator(type, record, other)

      expect(response).to have_http_status(:forbidden)
      expect(record.reload.creator_id).to eq(owner.person.id)
    end
  end

  it 'accepts the creator a record already has', :aggregate_failures do
    event = create(:better_together_event, creator: owner.person, privacy: 'public')

    update_creator('events', event, owner.person)

    expect(response).to have_http_status(:ok), response.body
    expect(event.reload.creator_id).to eq(owner.person.id)
  end

  it 'does not let a platform manager publish under another name', :aggregate_failures do
    manager = BetterTogether::User.find_by(email: 'manager@example.test') ||
              create(:better_together_user, :confirmed, :platform_manager)

    expect do
      post '/api/v1/posts', params: {
        data: { type: 'posts', attributes: { title: 'Attributed', content: 'Body' }, relationships: linked_to(other) }
      }.to_json, headers: api_auth_headers(manager)
    end.not_to change(BetterTogether::Post, :count)

    expect(response).to have_http_status(:forbidden)
  end
end
