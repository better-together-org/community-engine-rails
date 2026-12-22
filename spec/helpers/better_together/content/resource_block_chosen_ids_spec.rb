# frozen_string_literal: true

require 'rails_helper'

module BetterTogether
  module Content
    RSpec.describe BlocksHelper, 'records chosen by id' do
      let(:viewer_scope) do
        Module.new do
          def policy_scope(scope)
            "#{scope.name}Policy::Scope".constantize.new(nil, scope).resolve
          end
        end
      end
      let(:public_person) { create(:better_together_person, privacy: 'public') }
      let(:private_person) { create(:better_together_person, privacy: 'private') }
      let(:elsewhere) { create(:better_together_person, privacy: 'public', platform: create(:better_together_platform)) }
      let(:block) do
        PeopleBlock.new(resource_ids: [public_person, private_person, elsewhere].map(&:id).to_json)
      end

      before do
        configure_host_platform
        helper.extend(viewer_scope)
      end

      it 'lists only those the viewer may see on this platform' do
        expect(helper.resource_block_collection(block, BetterTogether::Person)).to contain_exactly(public_person)
      end
    end
  end
end
