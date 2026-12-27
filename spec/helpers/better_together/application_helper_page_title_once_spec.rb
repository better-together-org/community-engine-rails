# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::ApplicationHelper, '#page_title' do
  before do
    allow(helper).to receive_messages(host_platform: instance_double(BetterTogether::Platform, name: 'Foray NL'),
                                      turbo_native_app?: false)
  end

  it 'adds the platform name after a page title' do
    expect(helper.page_title('About')).to eq('About | Foray NL')
  end

  it 'says the platform name once when the page is titled with it' do
    expect(helper.page_title('Foray NL')).to eq('Foray NL')
  end

  it 'ignores whitespace around the title when comparing' do
    expect(helper.page_title("  Foray NL\n ").squish).to eq('Foray NL')
  end

  it 'says the name once when the captured title arrives already escaped' do
    allow(helper).to receive(:host_platform).and_return(instance_double(BetterTogether::Platform, name: "Fisher's Cove"))

    expect(helper.page_title(ERB::Util.html_escape("Fisher's Cove"))).to eq("Fisher's Cove")
  end
end
