# frozen_string_literal: true

require 'rails_helper'
require 'tmpdir'
require 'vips'

module BetterTogether # :nodoc:
  RSpec.describe ScreenshotCalloutProcessor do
    describe '.process' do
      let(:directory) { Dir.mktmpdir }
      let(:image_path) { File.join(directory, 'callout.png') }
      let(:entry) do
        { selector: '#target', title: 'Upload held', bullets: ['Held before release for O\'Reilly'],
          target: { x: 140, y: 210, width: 300, height: 120 } }
      end
      let(:white) { [255.0, 255.0, 255.0, 255.0] }

      after { FileUtils.remove_entry(directory) }

      it 'puts the text in a panel beside a wide screenshot and leaves the target contents untouched' do
        Vips::Image.black(1200, 800).new_from_image([255, 255, 255]).write_to_file(image_path)

        processed = described_class.process(image_path, callouts: [entry])
        image = Vips::Image.new_from_file(image_path)

        expect(image.width).to eq(1200 + described_class::SIDE_PANEL_WIDTH)
        expect(processed.first[:placement]).to include(side: 'right', x: a_value >= 1200)
        expect(image.getpoint(290, 270)).to eq(white)
        expect(image.getpoint(142, 212)).to eq(white) # the badge stays off the target
        expect(File.stat(image_path).mode & 0o777).to eq(0o644)
      end

      it 'moves the number badge off neighbouring content' do
        page = Vips::Image.black(1200, 800).new_from_image([255, 255, 255]).copy_memory
        (100..136).step(6) { |x| page = page.draw_rect([0, 0, 0], x, 205, 3, 45, fill: true) }
        page.write_to_file(image_path)

        described_class.process(image_path, callouts: [entry])

        result = Vips::Image.new_from_file(image_path)
        expect(result.getpoint(112, 225).first(3)).to eq([0.0, 0.0, 0.0]) # a stripe, still there
        expect(result.getpoint(110, 225).first(3)).to eq([255.0, 255.0, 255.0]) # and the gap beside it
      end

      it 'puts the text below a narrow screenshot, growing it to fit every callout' do
        Vips::Image.black(390, 600).new_from_image([255, 255, 255]).write_to_file(image_path)
        second = entry.merge(bullets: ['A long explanation. ' * 20], target: { x: 20, y: 400, width: 300, height: 90 })

        processed = described_class.process(image_path, callouts: [entry, second])
        image = Vips::Image.new_from_file(image_path)
        last = processed.last[:placement]

        expect(image.width).to eq(390)
        expect(processed.pluck(:number)).to eq([1, 2])
        expect(processed.map { |callout| callout[:placement][:y] }).to all(be >= 600)
        expect(image.height).to be >= last[:y] + last[:height]
      end

      it 'leaves the screenshot alone when no target is on screen' do
        Vips::Image.black(390, 600).new_from_image([255, 255, 255]).write_to_file(image_path)

        processed = described_class.process(image_path, callouts: [entry.merge(target: { x: 900, y: 900,
                                                                                         width: 10, height: 10 })])
        image = Vips::Image.new_from_file(image_path)

        expect(processed).to be_empty
        expect([image.width, image.height]).to eq([390, 600])
      end
    end
  end
end
