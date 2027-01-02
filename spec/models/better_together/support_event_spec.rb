# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::SupportEvent do
  it 'cannot be changed once written' do
    event = create(:better_together_support_event)

    expect { event.update!(action: 'viewed') }.to raise_error(ActiveRecord::ReadOnlyRecord)
  end
end
