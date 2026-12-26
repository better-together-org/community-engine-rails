# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::PagesHelper do
  before do
    configure_host_platform
    # Stub current_user to avoid Devise/Warden setup
    allow(helper).to receive(:current_user).and_return(nil)
    helper.define_singleton_method(:nav_permission_cache_stamp) { 'guest' }
  end

  describe '#page_show_cache_key' do
    let(:page) { create(:better_together_page) }

    it 'includes page attributes in cache key' do
      cache_key = helper.page_show_cache_key(page)

      expect(cache_key).to include('page-show')
      expect(cache_key).to include(page.id)
      expect(cache_key).to include(page.updated_at)
      expect(cache_key).to include(I18n.locale)
      expect(cache_key).to include('guest')
    end

    context 'when page has sidebar_nav' do
      let(:community) { BetterTogether::Platform.host.first.community }
      let(:nav) { create(:better_together_navigation_area, navigable: community) }
      let!(:page_with_sidebar) do
        create(:better_together_page, sidebar_nav: nav, protected: false)
      end
      let!(:nav_item) do
        create(:better_together_navigation_item,
               navigation_area: nav,
               linkable: page_with_sidebar,
               position: 1)
      end

      it 'includes sidebar_nav cache key' do
        initial_cache_key = helper.page_show_cache_key(page_with_sidebar)

        expect(initial_cache_key).to include(nav.cache_key_with_version)
      end

      it 'changes when navigation item linkable is updated' do
        initial_cache_key = helper.page_show_cache_key(page_with_sidebar)

        # Update the navigation item's linkable (creates a new page and assigns it)
        new_page = create(:better_together_page, protected: false)
        nav_item.update!(linkable: new_page)

        # Reload to get fresh cache key
        nav.reload
        new_cache_key = helper.page_show_cache_key(page_with_sidebar)

        expect(new_cache_key).not_to eq(initial_cache_key)
      end

      it 'changes when page title is updated through navigation items' do
        initial_cache_key = helper.page_show_cache_key(page_with_sidebar)

        # Update the page's title, which should touch navigation_items -> navigation_area
        page_with_sidebar.update!(title: 'Updated Title')

        # Reload to get fresh cache key
        nav.reload
        new_cache_key = helper.page_show_cache_key(page_with_sidebar)

        expect(new_cache_key).not_to eq(initial_cache_key)
      end
    end

    context 'when page has no sidebar_nav' do
      it 'handles nil sidebar_nav gracefully' do
        expect { helper.page_show_cache_key(page) }.not_to raise_error

        cache_key = helper.page_show_cache_key(page)

        expect(cache_key).to include('page-show')
      end
    end
  end

  describe 'block tabs' do
    let(:page) { create(:better_together_page) }

    let(:tab_block) do
      ->(label) { create(:better_together_content_rich_text).tap { |block| block.update!(tab_label: label) } }
    end

    it 'rebuilds a cached page when only a tab label changes' do
      block = tab_block.call('Dates')
      page.page_blocks.create!(block:, position: 0)

      expect { block.update!(tab_label: 'Schedule') }.to(change { helper.page_show_cache_key(page.reload) })
    end

    it 'keeps every block when two labels translate to the same title', :aggregate_failures do
      blocks = [tab_block.call('Food'), tab_block.call('Meals')]
      Mobility.with_locale(:fr) { blocks.each { |block| block.update!(tab_label: 'Repas') } }

      grouped = Mobility.with_locale(:fr) { helper.page_block_groups(blocks) }

      expect(grouped.first.first).to eq(:tabs)
      expect(grouped.first.last['Repas']).to eq(blocks)
    end
  end

  describe '#render_page_content' do
    let(:page) { create(:better_together_page) }

    # policy_scope comes from Pundit via the controller; a helper spec has no controller.
    before { helper.extend(Module.new { def policy_scope(scope) = scope }) }

    it 'scopes the cache by locale and visibility context' do
      content_blocks = [instance_double(BetterTogether::Content::Block)]
      allow(page).to receive(:content_blocks).and_return(content_blocks)
      allow(helper).to receive(:render).with(content_blocks).and_return('rendered-blocks')

      expect(Rails.cache).to receive(:fetch).with(
        ['page_content', page.cache_key_with_version,
         page.page_blocks.maximum(:updated_at),
         page.blocks.maximum(:updated_at),
         [[], helper.media_url_cache_context],
         I18n.locale, 'guest', 'v4'],
        expires_in: 1.minute
      ).and_yield

      expect(helper.render_page_content(page)).to eq('rendered-blocks')
    end

    it 'renders the passed page content blocks rather than relying on @page' do
      passed_page = create(:better_together_page)
      assigned_page = create(:better_together_page)
      passed_blocks = [instance_double(BetterTogether::Content::Block)]
      assigned_blocks = [instance_double(BetterTogether::Content::Block)]

      allow(passed_page).to receive(:content_blocks).and_return(passed_blocks)
      allow(assigned_page).to receive(:content_blocks).and_return(assigned_blocks)
      assign(:page, assigned_page)

      allow(helper).to receive(:render).with(passed_blocks).and_return('passed-page-blocks')

      helper.render_page_content(passed_page)

      expect(helper).to have_received(:render).with(passed_blocks)
    end
  end
end
