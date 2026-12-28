# frozen_string_literal: true

require 'rails_helper'

module BetterTogether
  module Content
    RSpec.describe RecordBlocksHelper, 'people block listing' do
      let(:viewer_scope) do
        Module.new do
          def policy_scope(scope)
            "#{scope.name}Policy::Scope".constantize.new(nil, scope).resolve
          end
        end
      end
      let(:zed) { create(:better_together_person, privacy: 'public', name: 'Zed Young') }
      let(:amy) { create(:better_together_person, privacy: 'public', name: 'Amy Adams') }
      let(:hidden_credit) { create(:better_together_person, privacy: 'public', name: 'Hidden Credit') }
      let(:private_person) { create(:better_together_person, privacy: 'private', name: 'Private Person') }
      let(:public_page) { create(:better_together_page, privacy: 'public', published_at: 1.day.ago) }
      let(:draft_page) { create(:better_together_page, privacy: 'public', published_at: nil) }

      def credit(person, page, role: 'editor')
        BetterTogether::Authorship.create!(author: person, authorable: page, role:)
      end

      def names(block)
        helper.record_block_collection(block).map(&:name)
      end

      before do
        configure_host_platform
        helper.extend(BlocksHelper)
        helper.extend(viewer_scope)
        credit(zed, public_page)
        credit(amy, public_page, role: 'author')
        credit(hidden_credit, draft_page)
        credit(private_person, public_page)
      end

      it 'lists only visible people credited on pages the viewer can open' do
        block = PeopleBlock.new(people_filter: 'contributors', item_limit: 50)

        expect(names(block)).to contain_exactly('Amy Adams', 'Zed Young')
      end

      it 'can order by name' do
        block = PeopleBlock.new(people_filter: 'contributors', people_order: 'name', item_limit: 50)

        expect(names(block)).to eq(['Amy Adams', 'Zed Young'])
      end

      it 'uses a name from another language when the current one has none' do
        block = PeopleBlock.new(people_filter: 'contributors', people_order: 'name', item_limit: 50)

        I18n.with_locale(:fr) do
          expect(helper.record_block_collection(block).map(&:id)).to eq([amy.id, zed.id])
        end
      end

      it 'can be fingerprinted for the block cache' do
        collection = helper.record_block_collection(PeopleBlock.new(people_filter: 'contributors', people_order: 'name'))

        expect(helper.collection_fingerprint(collection)).to be_present
      end
    end
  end
end
