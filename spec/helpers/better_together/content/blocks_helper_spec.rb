# frozen_string_literal: true

require 'rails_helper'

# Specs in this file have access to a helper object that includes
# the ContentBlocksHelper. For example:
#
# describe ContentBlocksHelper do
#   describe "string concat" do
#     it "concats two strings with spaces" do
#       expect(helper.concat_strings("this","that")).to eq("this that")
#     end
#   end
# end
module BetterTogether # :nodoc:
  RSpec.describe Content::BlocksHelper do
    describe '#sanitize_block_css' do
      context 'with safe CSS' do
        it 'returns the CSS unchanged' do
          css = '.my-class { color: red; }'
          expect(helper.sanitize_block_css(css)).to eq(css)
        end

        it 'preserves attribute selectors with quotes' do
          css = '.notification form[action*="mark_as_read"] .btn[type="submit"] { z-index: 1200; }'
          expect(helper.sanitize_block_css(css)).to eq(css)
        end

        it 'preserves child selectors' do
          css = '.card.journey-stage > .card-body { max-height: 50vh; }'
          expect(helper.sanitize_block_css(css)).to eq(css)
        end

        it 'preserves pseudo-selectors with quotes' do
          css = '.trix-content a[href]:not([href*="example.com"])::after { content: "\f35d"; }'
          expect(helper.sanitize_block_css(css)).to eq(css)
        end

        it 'preserves media queries' do
          css = '@media only screen and (min-width: 768px) { .hero-heading { font-size: 3em; } }'
          expect(helper.sanitize_block_css(css)).to eq(css)
        end

        it 'preserves CSS custom properties' do
          css = '.navbar { --bs-navbar-toggler-padding-x: 0.25rem; }'
          expect(helper.sanitize_block_css(css)).to eq(css)
        end

        it 'preserves important declarations' do
          css = '.element { color: #404de0 !important; }'
          expect(helper.sanitize_block_css(css)).to eq(css)
        end

        it 'preserves multiple selectors with various characters' do
          css = '.content_rich_text a, trix-editor a, .trix-content a { text-decoration: none; }'
          expect(helper.sanitize_block_css(css)).to eq(css)
        end
      end

      context 'with dangerous CSS patterns' do
        it 'removes expression() calls' do
          css = 'width: expression(alert("XSS"));'
          sanitized = helper.sanitize_block_css(css)
          expect(sanitized).not_to include('expression(')
          expect(sanitized).to eq('width: alert("XSS"));')
        end

        it 'removes expression() with different casing' do
          css = 'width: ExPrEsSiOn(alert("XSS"));'
          sanitized = helper.sanitize_block_css(css)
          expect(sanitized).not_to match(/expression\s*\(/i)
        end

        it 'removes javascript: URLs in url()' do
          css = 'background: url(javascript:alert("XSS"));'
          sanitized = helper.sanitize_block_css(css)
          expect(sanitized).not_to include('javascript:')
          # NOTE: The regex replaces the entire url(...) content but preserves closing paren
          expect(sanitized).to eq('background: url(""));')
        end

        it 'preserves safe url() calls' do
          css = 'background: url("/images/bg.png");'
          expect(helper.sanitize_block_css(css)).to eq(css)
        end

        it 'removes multiple dangerous patterns' do
          css = 'width: expression(alert(1)); background: url(javascript:void(0));'
          sanitized = helper.sanitize_block_css(css)
          expect(sanitized).not_to include('expression(')
          expect(sanitized).not_to include('javascript:')
        end
      end

      context 'with edge cases' do
        it 'returns empty string for nil input' do
          expect(helper.sanitize_block_css(nil)).to eq('')
        end

        it 'returns empty string for blank input' do
          expect(helper.sanitize_block_css('')).to eq('')
          # NOTE: sanitize_block_css treats whitespace-only as blank
          expect(helper.sanitize_block_css('   ')).to eq('')
        end

        it 'handles very long CSS strings' do
          long_css = '.class { color: red; }' * 1000
          expect(helper.sanitize_block_css(long_css)).to eq(long_css)
        end
      end
    end

    describe '#sanitize_block_html' do
      it 'allows safe HTML tags' do
        html = '<p>Hello <strong>world</strong></p>'
        expect(helper.sanitize_block_html(html)).to eq(html)
      end

      it 'removes script tags' do
        html = '<p>Hello</p><script>alert("XSS")</script>'
        sanitized = helper.sanitize_block_html(html)
        expect(sanitized).not_to include('<script>')
        expect(sanitized).to include('<p>Hello</p>')
      end

      it 'allows whitelisted attributes' do
        html = '<a href="http://example.com" class="link" target="_blank">Link</a>'
        expect(helper.sanitize_block_html(html)).to eq(html)
      end

      it 'keeps a labelled navigation landmark such as an accessible breadcrumb' do
        html = '<nav aria-label="Breadcrumb"><ol class="breadcrumb"><li class="breadcrumb-item"><a href="/en/ships">Ships</a></li>' \
               '<li class="breadcrumb-item active" aria-current="page">MIRA BAY</li></ol></nav>'
        sanitized = helper.sanitize_block_html(html)

        expect(sanitized).to include('<nav aria-label="Breadcrumb">', 'aria-current="page"', '</nav>')
      end

      it 'still strips event handlers and unsafe protocols from navigation markup' do
        sanitized = helper.sanitize_block_html('<nav onclick="x()" aria-label="Menu"><a href="javascript:alert(1)">Go</a></nav>')

        expect(sanitized).not_to include('onclick')
        expect(sanitized).not_to include('javascript:')
        expect(sanitized).to include('aria-label="Menu"')
      end

      it 'keeps an accessible data table with scope, colspan and caption' do
        html = '<table class="table" id="species"><caption>Species</caption><thead><tr><th scope="col">Name</th>' \
               '<th scope="col" colspan="2">Notes</th></tr></thead><tbody><tr><th scope="row">Morel</th>' \
               '<td>Spring</td><td rowspan="2">Rare</td></tr></tbody></table>'
        sanitized = helper.sanitize_block_html(html)

        expect(sanitized).to include('<table class="table" id="species">', '<caption>Species</caption>',
                                     'scope="col"', 'colspan="2"', 'rowspan="2"', 'scope="row"')
      end

      it 'keeps section, details and summary, id and role' do
        html = '<section id="faq" role="region" aria-label="FAQ"><details open><summary>Q</summary><p>A</p></details></section>'
        sanitized = helper.sanitize_block_html(html)

        expect(sanitized).to include('<section id="faq" role="region" aria-label="FAQ">', '<details open>',
                                     '<summary>Q</summary>')
      end

      it 'still strips scripts, handlers and javascript links from table markup' do
        sanitized = helper.sanitize_block_html(
          '<table onclick="x()"><tr><td><a href="javascript:alert(1)">x</a><script>alert(1)</script></td></tr></table>'
        )

        expect(sanitized).not_to include('onclick', 'javascript:', '<script')
        expect(sanitized).to include('<table>')
      end

      it 'keeps images with their size and loading hints' do
        html = '<img src="/f/poster" alt="Foray poster" width="420" height="544" loading="lazy" decoding="async">'

        expect(helper.sanitize_block_html(html)).to include('width="420"', 'height="544"', 'loading="lazy"', 'decoding="async"')
      end

      it 'keeps semantic inline text, dates, addresses and definition lists' do
        html = '<address>1 Main St</address><p><time datetime="2026-09-12">Sep 12</time> <abbr title="Newfoundland">NL</abbr> ' \
               '<cite>Voitk</cite> H<sub>2</sub>O <mark>x</mark> <small>s</small></p>' \
               '<dl><dt>Term</dt><dd>Meaning</dd></dl><ol start="3" type="a"><li>c</li></ol>'
        sanitized = helper.sanitize_block_html(html)

        expect(sanitized).to include('<address>', 'datetime="2026-09-12"', '<abbr title="Newfoundland">', '<cite>', '<sub>',
                                     '<mark>', '<small>', '<dl>', '<dt>', '<dd>', 'start="3"')
      end

      it 'keeps sectioning elements and the language of a passage' do
        html = '<article lang="fr"><header><h2>Titre</h2></header><aside>Note</aside><footer>Fin</footer></article>'

        expect(helper.sanitize_block_html(html)).to include('<article lang="fr">', '<header>', '<aside>', '<footer>')
      end

      it 'still strips data attributes, forms, objects and active content from richer markup' do
        html = '<div data-controller="x"><form action="/x"><input name="a"></form><object data="x"></object>' \
               '<embed src="x"><style>p{}</style><img src="x" onerror="alert(1)" width="1"><a cite="javascript:x" href="/ok">k</a></div>'
        sanitized = helper.sanitize_block_html(html)

        expect(sanitized).not_to include('data-controller', '<form', '<input', '<object', '<embed', '<style', 'onerror', 'javascript:')
        expect(sanitized).to include('width="1"', 'href="/ok"')
      end

      it 'removes iframe tags so embeds must use dedicated block types' do
        html = '<p>Before</p><iframe src="https://forms.btsdev.ca/s/example" title="Survey"></iframe><p>After</p>'
        sanitized = helper.sanitize_block_html(html)

        expect(sanitized).not_to include('<iframe')
        expect(sanitized).to include('<p>Before</p>')
        expect(sanitized).to include('<p>After</p>')
      end
    end

    describe '#acceptable_image_file_types' do
      it 'returns valid image content types' do
        types = helper.acceptable_image_file_types
        expect(types).to be_an(Array)
        expect(types).to include('image/jpeg', 'image/png', 'image/gif')
      end
    end

    describe '#temp_id_for' do
      let(:persisted_model) { double('Model', persisted?: true, id: 123) } # rubocop:todo RSpec/VerifiedDoubles
      let(:new_model) { double('Model', persisted?: false) } # rubocop:todo RSpec/VerifiedDoubles

      it 'returns model id for persisted models' do
        expect(helper.temp_id_for(persisted_model)).to eq(123)
      end

      it 'returns temp_id for new models' do
        temp_id = 'temp-uuid-123'
        expect(helper.temp_id_for(new_model, temp_id: temp_id)).to eq(temp_id)
      end

      it 'generates a UUID for new models by default' do
        result = helper.temp_id_for(new_model)
        expect(result).to be_a(String)
        expect(result).to match(/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i)
      end
    end

    describe '#mermaid_controller_attributes' do
      let(:markdown_with_mermaid) do
        create(:content_markdown,
               markdown_source: "# Test\n\n```mermaid\ngraph TD\n  A-->B\n```")
      end

      let(:markdown_without_mermaid) do
        create(:content_markdown,
               markdown_source: "# Test\n\nNo diagrams here")
      end

      context 'when markdown contains mermaid diagrams' do
        it 'returns data attributes with controller' do
          result = helper.mermaid_controller_attributes(markdown_with_mermaid)
          expect(result).to eq({ data: { controller: 'better-together--mermaid' } })
        end

        it 'returns a hash with data key' do
          result = helper.mermaid_controller_attributes(markdown_with_mermaid)
          expect(result).to have_key(:data)
        end

        it 'sets correct controller name' do
          result = helper.mermaid_controller_attributes(markdown_with_mermaid)
          expect(result[:data][:controller]).to eq('better-together--mermaid')
        end
      end

      context 'when markdown does not contain mermaid diagrams' do
        it 'returns empty hash' do
          result = helper.mermaid_controller_attributes(markdown_without_mermaid)
          expect(result).to eq({})
        end
      end

      context 'when markdown content has minimal non-mermaid text' do
        let(:markdown_minimal) do
          create(:content_markdown, :simple)
        end

        it 'returns empty hash' do
          result = helper.mermaid_controller_attributes(markdown_minimal)
          expect(result).to eq({})
        end
      end
    end

    describe '#dynamic_block_cache_stamp' do
      let(:community) { create(:better_together_community) }

      before do
        helper.extend(BetterTogether::PagesHelper)
        helper.extend(Module.new { def policy_scope(scope) = scope.all })
        allow(helper).to receive(:page_visibility_cache_context).and_return('viewer')
      end

      it 'is nil for blocks that list no records' do
        expect(helper.dynamic_block_cache_stamp(create(:content_markdown))).to be_nil
      end

      it 'changes when a scanned file is released, which does not touch the upload' do
        upload = create(:better_together_upload)
        helper.extend(Module.new { def policy(_record) = Struct.new(:download?).new(true) })
        allow(upload).to receive(:content_security_releasable?).and_return(false, true)

        expect(helper.send(:upload_fingerprint, upload)).not_to eq(helper.send(:upload_fingerprint, upload))
      end

      it 'changes when a listed event is added, so a cached page is rebuilt' do
        block = create(:content_events_block, event_scope: 'all')
        before_stamp = helper.dynamic_block_cache_stamp(block)

        create(:event)

        expect(helper.dynamic_block_cache_stamp(block)).not_to eq(before_stamp)
      end

      it 'changes when an upcoming event leaves the upcoming window' do
        block = create(:content_events_block, event_scope: 'upcoming')
        event = create(:event, starts_at: 1.day.from_now, ends_at: 2.days.from_now)
        before_stamp = helper.dynamic_block_cache_stamp(block)

        event.update_columns(starts_at: 2.days.ago, ends_at: 1.day.ago) # rubocop:disable Rails/SkipsModelValidations

        expect(helper.dynamic_block_cache_stamp(block)).not_to eq(before_stamp)
      end

      it 'changes when a checklist item is added to a checklist block' do
        checklist = create(:better_together_checklist)
        block = BetterTogether::Content::ChecklistBlock.new(checklist_id: checklist.id, platform: checklist.platform)
        before_stamp = helper.dynamic_block_cache_stamp(block)

        create(:better_together_checklist_item, checklist:)

        expect(helper.dynamic_block_cache_stamp(block)).not_to eq(before_stamp)
      end

      it "does not read another platform's checklist" do
        checklist = create(:better_together_checklist)
        block = BetterTogether::Content::ChecklistBlock.new(checklist_id: checklist.id,
                                                            platform: create(:better_together_platform))

        expect(block.checklist).to be_nil
      end
    end
  end
end
