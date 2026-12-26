# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Stimulus attribute names' do # rubocop:disable RSpec/DescribeClass
  # A `better_together--x-target` key inside `data:` renders as `data-better-together--…` and matches nothing.
  let(:broken) do
    suffix = '(?:target|value|class|param|outlet)'
    Regexp.union(
      /(?<!data-)(['"])better_together--[\w-]+-#{suffix}\1\s*(?::|=>)/,
      /better_together__profile_url_preview_#{suffix}:/,
      # One hyphen after the namespace names no controller.
      /data-better_together-[a-z]/
    )
  end

  it 'writes underscore controller attributes literally in every view and helper' do
    root = BetterTogether::Engine.root
    offenders = Dir[root.join('app/**/*.{erb,rb}')].select { |file| File.read(file).match?(broken) }

    expect(offenders).to be_empty
  end
end
