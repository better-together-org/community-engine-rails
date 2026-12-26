# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'PDF reader block picker DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:platform) { BetterTogether::Platform.find_by(host: true) }

  def upload(name, creator:, privacy:, content_type: 'application/pdf')
    build(:better_together_upload, creator:, privacy: 'private', platform:, name:).tap do |record|
      record.file.attach(io: StringIO.new("%PDF-1.4 #{name}"), filename: "#{name}.pdf", content_type:, identify: false)
      record.save!
      BetterTogether::Upload.where(id: record.id).update_all(privacy:)
    end
  end

  it 'offers imported public PDFs and keeps the placed one, without other private files or other types' do
    imported = upload('imported', creator: nil, privacy: 'public')
    other_private = upload('theirs', creator: create(:better_together_person), privacy: 'private')
    picture = upload('picture', creator: nil, privacy: 'public', content_type: 'image/png')
    placed = upload('placed', creator: nil, privacy: 'private')
    block = create(:content_pdf_reader_block, upload: placed)

    get better_together.edit_content_block_path(block, locale: I18n.default_locale)
    select = Nokogiri::HTML5(response.body).at_css('.pdf-reader-block-upload-field select[name$="[upload_id]"]')
    values = select.css('option').map { |option| option['value'] }.compact_blank

    expect(values).to include(imported.id, placed.id)
    expect(values).not_to include(other_private.id, picture.id)
    expect(select.at_css('option[selected]')['value']).to eq(placed.id)
    # A private file placed by someone else stays selected without showing its name.
    expect(select.at_css('option[selected]').text).to eq('Current file')
  end
end
