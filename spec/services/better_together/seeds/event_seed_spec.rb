# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Seeds::Plant, 'events' do # rubocop:disable RSpec/DescribeMethod, RSpec/SpecFilePathFormat
  let(:platform) { create(:better_together_platform) }
  let(:dir) { Dir.mktmpdir('seed-packet') }
  let(:records) do
    {
      page: [{ 'key' => 'report-2024', 'attributes' => { 'slug' => 'report-2024', 'privacy' => 'public' },
               'translations' => { 'en' => { 'title' => 'Report' } } }],
      event: [{ 'key' => 'gathering-2024',
                'attributes' => { 'privacy' => 'public', 'date_precision' => 'day', 'starts_at' => '2024-10-04',
                                  'ends_at' => '2024-10-06', 'timezone' => 'America/St_Johns',
                                  'status' => 'confirmed', 'place_name' => 'Harbour Park' },
                'translations' => { 'en' => { 'name' => 'Autumn gathering' } },
                'refs' => { 'main_page' => 'page:report-2024' } }]
    }
  end

  before { build_packet(dir, records:) }

  after { FileUtils.remove_entry(dir) }

  def plant = described_class.call(path: dir, platform:, apply: true)

  def event = BetterTogether::Event.find_by(platform:)

  it 'keeps the days as written in the event time zone, with the place and main page' do
    expect(plant).to include(errors: [])

    expect(event.dates_label).to eq('October 4-6, 2024')
    expect(event.location.name).to eq('Harbour Park')
    expect(event.main_page.slug).to eq('report-2024')
  end

  it 'creates nothing new when planted again' do
    plant

    expect { plant }.not_to change(BetterTogether::Geography::LocatableLocation, :count)
    expect(plant).to include(created: 0, errors: [])
  end
end
