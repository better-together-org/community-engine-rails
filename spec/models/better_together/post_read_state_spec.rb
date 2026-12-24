# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::PostReadState do
  let(:post_record) { create(:better_together_post, published_at: 1.day.ago) }
  let(:person) { create(:better_together_person) }

  it 'keeps one mark per person and post, moved forward by each visit', :aggregate_failures do
    described_class.read!(person, post_record)
    first = described_class.last_read_at(person, post_record)
    described_class.read!(person, post_record)

    expect(described_class.last_read_at(person, post_record)).to be > first
    expect(described_class.where(person:, post: post_record).count).to eq(1)
  end

  it 'goes with the account' do
    described_class.read!(person, post_record)

    BetterTogether::PersonDeletionAnonymizer.call(person:)

    expect(described_class.where(person:)).to be_empty
  end

  it 'goes with the post' do
    described_class.read!(person, post_record)

    expect { post_record.destroy! }.to change(described_class, :count).by(-1)
  end
end
