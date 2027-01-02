# frozen_string_literal: true

require 'rails_helper'
require 'ripper'

# Static rules for spec/journeys, see docs/development/stakeholder_journeys.md.
module JourneySpecContract
  BANNED = %w[sleep skip pending xit xdescribe xcontext xspecify xexample xscenario save_screenshot rescue].freeze
  # The only allowed forms: the home page, the host dashboard, or a link read from a captured email
  # by a method whose name starts with email_link.
  ALLOWED_VISIT = /\Avisit[ (]\s*(?:(?:better_together\.)?(?:home_page_path|host_dashboard_path)\b|email_link\w*\b)/
  # `visit` followed by an argument; a local variable of the same name is not a call.
  VISIT_CALL = /\Avisit(?:\(|[ \t]+(?=['"a-zA-Z_@]))/
  TOP_LEVEL_GROUP = /^(?:RSpec\.)?(?:describe|feature)\b.*?\bdo\b/m

  class << self
    def violations(source)
      tag_violations(source) + token_violations(source)
    end

    # Lines that jump to a page instead of clicking to it.
    def direct_visits(source)
      lines = source.lines
      Ripper.lex(source).filter_map do |(line, column), type, token|
        next unless type == :on_ident && token == 'visit'

        rest = lines[line - 1].byteslice(column..)
        line if rest.match?(VISIT_CALL) && !rest.match?(ALLOWED_VISIT)
      end
    end

    private

    def tag_violations(source)
      groups = source.scan(TOP_LEVEL_GROUP)
      return [] if groups.any? && groups.all? { |group| group.match?(/:journey\b/) }

      ['every top-level describe or feature needs the :journey tag']
    end

    # Reads tokens, so words inside comments and strings are ignored.
    def token_violations(source)
      lines = source.lines
      Ripper.lex(source).filter_map do |(line, column), type, token|
        next unless %i[on_ident on_kw on_label].include?(type)

        name = token.delete_suffix(':')
        next "line #{line}: #{name}" if BANNED.include?(name)
        next unless name == 'visit'

        "line #{line}: visit" unless lines[line - 1].byteslice(column..).match?(ALLOWED_VISIT)
      end
    end
  end
end

RSpec.describe 'stakeholder journey specs' do # rubocop:disable RSpec/DescribeClass
  it 'follow the journey rules' do
    root = BetterTogether::Engine.root
    problems = Dir[root.join('spec/journeys/**/*_spec.rb')].flat_map do |path|
      JourneySpecContract.violations(File.read(path)).map { |problem| "#{path.delete_prefix("#{root}/")}: #{problem}" }
    end

    expect(problems).to be_empty, problems.join("\n")
  end

  describe 'the checker' do
    let(:problems_in) do
      lambda do |body, tags = ':journey, :js, :no_auth'|
        JourneySpecContract.violations("RSpec.describe 'X', #{tags} do\n  it 'y' do\n    #{body}\n  end\nend\n")
      end
    end

    it 'accepts the allowed visits and ignores words in strings and comments' do
      [
        'visit better_together.home_page_path(locale: I18n.default_locale)',
        'visit better_together.host_dashboard_path',
        'visit email_link(mail)',
        'expect(page).to have_text("pending, do not skip") # no sleep'
      ].each { |body| expect(problems_in.call(body)).to be_empty, body }
    end

    it 'rejects banned calls, other visits and a missing tag' do
      [
        'sleep 1', 'skip', "pending 'later'", "page.save_screenshot('a.png')", 'click_on("a") rescue nil',
        'visit better_together.posts_path', "visit '/en/posts'", 'page.visit(root_url)'
      ].each { |body| expect(problems_in.call(body)).not_to be_empty, body }
      expect(problems_in.call('click_on "a"', ':js')).not_to be_empty
      expect(JourneySpecContract.violations("RSpec.describe 'X', :journey do\n  xit('y') {}\nend\n")).not_to be_empty
      expect(JourneySpecContract.violations("RSpec.describe 'X', :journey, skip: true do\nend\n")).not_to be_empty
    end
  end
end
