# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Page do # rubocop:disable RSpec/SpecFilePathFormat
  let(:page) { create(:better_together_page) }

  describe '#sidebar_nav' do
    it "accepts a menu of the page's platform" do
      page.sidebar_nav = create(:better_together_navigation_area, platform: page.platform)

      expect(page).to be_valid
    end

    it "rejects another platform's menu", :aggregate_failures do
      page.sidebar_nav = create(:better_together_navigation_area, platform: create(:better_together_platform))

      expect(page).not_to be_valid
      expect(page.errors[:sidebar_nav]).to be_present
    end
  end
end
