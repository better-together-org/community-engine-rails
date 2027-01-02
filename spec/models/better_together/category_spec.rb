# frozen_string_literal: true

require 'rails_helper'

module BetterTogether # :nodoc:
  RSpec.describe Category do
    describe 'factory' do
      it 'creates a valid category' do
        category = build(:category)
        expect(category).to be_valid
        expect(category.effective_privacy).to eq('public')
      end

      it 'creates categories with custom icons' do
        category = create(:category, :with_custom_icon)
        expect(category.icon).to eq('fas fa-star')
      end
    end

    describe 'color' do
      it 'touches categorized records when it changes, so cached cards redraw' do
        category = create(:category)
        post = create(:better_together_post)
        post.categories << category
        post.update_column(:updated_at, 1.day.ago)

        expect { category.update!(color: '#D55E00') }.to(change { post.reload.updated_at })
      end

      it 'is optional' do
        expect(build(:category, color: nil)).to be_valid
      end

      it 'accepts a six digit hex value' do
        expect(build(:category, color: '#0072B2')).to be_valid
      end

      it 'rejects anything else' do
        %w[red #fff #0072B2ff url(x)].each do |value|
          expect(build(:category, color: value)).not_to be_valid, value
        end
      end

      it 'gives readable text for any background' do
        %w[#ffffff #000000 #0072B2 #E69F00 #6b6b6b #777777 #7a7a7a].each do |value|
          text = build(:category, color: value).color_text
          expect(ColorContrast.contrast_ratio(value, text)).to be >= 4.5
        end
      end

      it 'has no text colour without a colour' do
        expect(build(:category, color: nil).color_text).to be_nil
      end
    end

    describe 'associations' do
      it { is_expected.to have_many(:categorizations).dependent(:destroy) }
      it { is_expected.to have_many(:pages).through(:categorizations) }
    end

    describe 'privacy' do
      it 'is exempt from the platform privacy ceiling' do
        expect(build(:category).privacy_ceiling_exempt?).to be true
      end

      it 'stays public even under a private platform, reproducing CategoryBuilder seeding' do
        # db/seeds.rb creates the host platform private; categories are shared taxonomy.
        # Reuse the host platform from the global seed helper (only one host row allowed).
        host_platform = BetterTogether::Platform.find_by!(host: true)
        host_platform.update_column(:privacy, 'private')
        category = build(:category, platform: host_platform, privacy: 'public')

        expect(category).to be_valid
      end
    end

    describe 'validations' do
      it { is_expected.to validate_presence_of(:name) }
      it { is_expected.to validate_presence_of(:type) }
    end

    describe 'translatable attributes' do
      it 'has translatable name' do
        category = create(:category, name: 'Test Category')
        expect(category.name).to eq('Test Category')
      end

      it 'has translatable description' do
        category = create(:category, description: 'Test Description')
        expect(category.description).to be_present
      end
    end

    describe '#as_category' do
      it 'returns self when already base class' do
        category = create(:category)
        expect(category.as_category).to eq(category)
      end

      it 'converts subclass to base Category' do
        event_category = create(:event_category)
        as_category = event_category.as_category

        expect(as_category).to be_a(described_class)
        expect(as_category.id).to eq(event_category.id)
      end
    end

    describe 'STI behavior' do
      it 'uses type column for STI' do
        category = create(:category)
        expect(category.type).to eq('BetterTogether::Category')
      end

      it 'supports subclasses like EventCategory' do
        event_category = create(:event_category)
        expect(event_category).to be_a(described_class)
        expect(event_category.type).to eq('BetterTogether::EventCategory')
      end
    end

    describe 'categorization' do
      it 'can categorize pages' do
        category = create(:category)
        page = create(:page)
        categorization = create(:categorization,
                                category: category,
                                categorizable: page)

        expect(category.pages).to include(page)
        expect(category.categorizations).to include(categorization)
      end

      it 'removes categorizations when destroyed' do
        category = create(:category)
        page = create(:page)
        create(:categorization, category: category, categorizable: page)

        expect { category.destroy }.to change(Categorization, :count).by(-1)
      end
    end

    describe '.used_by' do
      it 'returns distinct categories used by a relation, alphabetically sorted' do
        page1 = create(:page)
        page2 = create(:page)
        uncategorized_page = create(:page)
        category_b = create(:category, name: 'Bravo')
        category_a = create(:category, name: 'Alpha')
        create(:categorization, category: category_b, categorizable: page1)
        create(:categorization, category: category_a, categorizable: page2)

        result = described_class.used_by(BetterTogether::Page.where(id: [page1.id, page2.id, uncategorized_page.id]))

        expect(result).to eq([category_a, category_b])
      end

      it 'does not duplicate a category used by multiple records in the relation' do
        page1 = create(:page)
        page2 = create(:page)
        category = create(:category)
        create(:categorization, category:, categorizable: page1)
        create(:categorization, category:, categorizable: page2)

        result = described_class.used_by(BetterTogether::Page.where(id: [page1.id, page2.id]))

        expect(result).to eq([category])
      end

      it 'returns an empty array when the relation has no categorized records' do
        page = create(:page)

        result = described_class.used_by(BetterTogether::Page.where(id: page.id))

        expect(result).to eq([])
      end
    end

    describe 'identifier behavior' do
      it 'generates unique identifiers' do
        cat1 = create(:category)
        cat2 = create(:category)

        expect(cat1.identifier).to be_present
        expect(cat2.identifier).to be_present
        expect(cat1.identifier).not_to eq(cat2.identifier)
      end
    end

    describe 'icon attribute' do
      it 'has default icon value' do
        category = create(:category)
        expect(category.icon).to be_present
      end

      it 'stores custom icon value when provided' do
        category = create(:category, icon: 'fas fa-star')
        expect(category.icon).to eq('fas fa-star')
      end
    end

    it_behaves_like 'platform scoped identifier', factory: :category
  end
end
