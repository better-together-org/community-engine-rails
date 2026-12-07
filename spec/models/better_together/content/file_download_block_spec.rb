# frozen_string_literal: true

require 'rails_helper'

module BetterTogether
  module Content
    RSpec.describe FileDownloadBlock do
      subject(:block) { described_class.new(upload_id: upload.id) }

      let(:upload) do
        create(:better_together_upload, privacy: 'public').tap do |record|
          record.file.attach(io: StringIO.new('data'), filename: 'minutes.pdf', content_type: 'application/pdf')
        end
      end

      it 'is a subclass of Content::Block' do
        expect(described_class.superclass).to eq(BetterTogether::Content::Block)
      end

      it 'is content_addable' do
        expect(described_class.content_addable?).to be true
      end

      it 'requires an upload' do
        block.upload_id = ''
        block.valid?
        expect(block.errors[:upload_id]).not_to be_empty
      end

      it 'is valid with an upload id' do
        expect(block).to be_valid
      end

      it 'defaults to downloading rather than opening inline' do
        expect(block.open_inline?).to be false
      end

      it 'finds its upload' do
        expect(block.upload).to eq(upload)
      end

      it 'returns nil for an unknown upload' do
        block.upload_id = SecureRandom.uuid
        expect(block.upload).to be_nil
      end

      describe '#display_label' do
        it 'prefers the block label' do
          block.label = 'Board minutes'
          expect(block.display_label).to eq('Board minutes')
        end

        it 'falls back to the file name' do
          expect(block.display_label).to eq('minutes.pdf')
        end
      end

      it 'permits all of its attributes' do
        expect(described_class.extra_permitted_attributes)
          .to include(:upload_id, :open_inline, :label, :description, :preview_image)
      end

      describe 'preview' do
        let(:png) { Base64.decode64('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==') }

        it 'draws the first page of a PDF when the server can' do
          skip 'pdftoppm (poppler-utils) is not installed' unless ActiveStorage::Previewer::PopplerPDFPreviewer.pdftoppm_exists?

          expect(block.preview_representation).to be_a(ActiveStorage::Preview)
        end

        it 'has no preview for a file type that cannot be drawn' do
          zip = create(:better_together_upload, privacy: 'public').tap do |record|
            record.file.attach(io: StringIO.new('data'), filename: 'notes.zip', content_type: 'application/zip')
          end
          block.upload_id = zip.id
          expect(block.preview_representation).to be_nil
        end

        it 'offers no preview for a private upload, so its cover cannot leak through a public block' do
          secret = create(:better_together_upload, privacy: 'private').tap do |record|
            record.file.attach(io: StringIO.new('data'), filename: 'minutes.pdf', content_type: 'application/pdf')
          end
          block.upload_id = secret.id
          block.preview_image.attach(io: StringIO.new(png), filename: 'cover.png', content_type: 'image/png')
          expect(block.preview_representation).to be_nil
        end

        it 'uses an attached preview image first' do
          block.preview_image.attach(io: StringIO.new(png), filename: 'cover.png',
                                     content_type: 'image/png')
          expect(block.preview_representation).to eq(block.preview_image)
        end

        it 'rejects a non-image preview' do
          block.preview_image.attach(io: StringIO.new('x'), filename: 'a.txt', content_type: 'text/plain')
          expect(block).not_to be_valid
        end
      end
    end
  end
end
