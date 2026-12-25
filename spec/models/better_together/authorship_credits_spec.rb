# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Authorship do
  let(:person) { create(:better_together_person) }
  let(:page_record) { create(:better_together_page) }

  describe 'pages' do
    it 'stores page numbers in details and keeps other keys' do
      credit = described_class.create!(authorable: page_record, author: person, details: { 'github_handle' => 'x' })
      credit.update!(pages: ' 12-15, iv ')

      expect(credit.reload.details).to eq('github_handle' => 'x', 'pages' => '12-15, iv')
      credit.update!(pages: '')
      expect(credit.reload.details).to eq('github_handle' => 'x')
    end

    it 'refuses text that is not page numbers' do
      credit = described_class.new(authorable: page_record, author: person, pages: '<b>12</b>')

      expect(credit).not_to be_valid
      expect(credit.errors[:pages]).to be_present
    end
  end

  describe 'one credit per contributor, role and kind' do
    before { described_class.create!(authorable: page_record, author: person, role: 'photographer') }

    it 'refuses the same credit again and allows another role' do
      expect(described_class.new(authorable: page_record, author: person, role: 'photographer')).not_to be_valid
      expect(described_class.new(authorable: page_record, author: person, role: 'artist')).to be_valid
    end

    it 'refuses two identical new rows saved with the record (AC-P9)' do
      other = create(:better_together_person)
      page_record.contributions_attributes = Array.new(2) { { author_id: other.id, author_type: other.class.name } }

      expect(page_record).not_to be_valid
      expect(page_record.errors[:base]).to include(I18n.t('errors.messages.duplicate_contribution'))
    end
  end

  describe 'saving several rows at once' do
    let(:other) { create(:better_together_person) }
    let!(:first) { described_class.create!(authorable: page_record, author: person, role: 'editor') }
    let!(:second) { described_class.create!(authorable: page_record, author: other, role: 'editor') }

    let(:save_rows) do
      lambda do |*rows|
        BetterTogether::Page.find(page_record.id).tap { |record| record.contributions_attributes = rows }.save
      end
    end

    it 'accepts removing a credit and giving its person to another row' do
      expect(save_rows.call({ id: second.id, _destroy: '1' }, { id: first.id, author_id: other.id })).to be(true)
      expect(first.reload.author_id).to eq(other.id)
    end

    it 'accepts two rows swapping people' do
      expect(save_rows.call({ id: first.id, author_id: other.id }, { id: second.id, author_id: person.id })).to be(true)
    end

    it 'refuses two saved rows edited into the same credit' do
      third = described_class.create!(authorable: page_record, author: person, role: 'artist')

      expect(save_rows.call({ id: first.id, role: 'reviewer' }, { id: third.id, role: 'reviewer' })).to be(false)
    end
  end

  describe 'platform' do
    let(:other_platform) { create(:better_together_platform) }

    it "takes the credited record's platform, not the request's (AC-P10)" do
      record = create(:better_together_page, platform: other_platform)

      expect(described_class.create!(authorable: record, author: person, platform: nil).platform_id).to eq(other_platform.id)
    end

    it 'refuses a platform different from the record' do
      credit = described_class.new(authorable: page_record, author: person, platform: other_platform)

      expect(credit).not_to be_valid
      expect(credit.errors[:platform]).to be_present
    end
  end

  describe 'roles and listable records' do
    it 'offers photographer and artist but not cover artist on pages and posts (AC-P7)' do
      [BetterTogether::Page, BetterTogether::Post].each do |model|
        expect(model.contribution_roles).to include('photographer', 'artist')
        expect(model.contribution_roles).not_to include('cover_artist')
      end
    end

    it 'lists credits from pages, posts and publication records' do
      expect(BetterTogether::Authorable.listable_models)
        .to eq([BetterTogether::Page, BetterTogether::Post, BetterTogether::Publication,
                BetterTogether::PublicationArticle, BetterTogether::PublicationIssue])
    end

    it 'translates role labels' do
      I18n.with_locale(:fr) { expect(page_record.contribution_role_label('photographer')).to eq('Photographes') }
    end
  end

  describe 'moving a credit to another record' do
    it 'refuses one the person already holds there' do
      person = create(:better_together_person)
      first, second = create_list(:better_together_page, 2)
      described_class.create!(author: person, authorable: second, role: 'editor')
      moved = described_class.create!(author: person, authorable: first, role: 'editor')

      expect(moved.update(authorable_id: second.id)).to be(false)
      expect(moved.errors[:author_id]).to be_present
    end
  end
end
