# frozen_string_literal: true

require 'rails_helper'

# The API resources that build their own queries must leave held records out too.
RSpec.describe 'Held content in the API', :no_auth do
  let(:platform) { configure_host_platform }
  let(:writer) { create(:better_together_user, :confirmed) }
  let(:reader) { create(:better_together_user, :confirmed) }

  before do
    Current.platform = platform
    create(:better_together_monitoring_rule, platform:, value: 'threat', severity: 'high')
  end

  after { Current.platform = nil }

  def get_as(user, path)
    get path, headers: api_auth_headers(user, token: api_sign_in_and_get_token(user))
    response.body
  end

  it 'AC-S5 keeps a held message from the other participants' do
    message = create(:better_together_message, sender: writer.person, content: 'a threat')
    message.conversation.participants |= [writer.person, reader.person]
    expect(message).to be_held

    expect(get_as(reader, better_together.api_v1_messages_path)).not_to include('a threat')
    expect(get_as(writer, better_together.api_v1_messages_path)).to include('a threat')
  end

  it 'AC-S5 keeps a held event out of the events list' do
    create(:better_together_event, platform:, privacy: 'public', creator: writer.person, name: 'A threat night')

    expect(get_as(reader, better_together.api_v1_events_path)).not_to include('A threat night')
  end
end
