# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'File download block picker DOM contract', :as_platform_manager, type: :request do
  let(:platform) { BetterTogether::Platform.find_by(host: true) }

  def upload(name, creator:, privacy:)
    build(:better_together_upload, creator:, privacy: 'private', platform:, name:).tap do |record|
      record.file.attach(io: StringIO.new(name), filename: "#{name}.txt", content_type: 'text/plain')
      record.save!
      BetterTogether::Upload.where(id: record.id).update_all(privacy:)
    end
  end

  def offered(block)
    get better_together.edit_content_block_path(block, locale: I18n.default_locale)
    select = Nokogiri::HTML5(response.body).at_css('.file-download-block-upload-field select[name$="[upload_id]"]')
    [select.css('option').map { |o| o['value'] }.compact_blank, select.at_css('option[selected]')&.[]('value')]
  end

  it 'offers imported public files and keeps the placed one, without offering other private files' do
    imported = upload('imported', creator: nil, privacy: 'public')
    other_private = upload('theirs', creator: create(:better_together_person), privacy: 'private')
    placed = upload('placed', creator: nil, privacy: 'private')
    block = create(:content_file_download_block, upload_id: placed.id)

    values, selected = offered(block)

    expect(values).to include(imported.id, placed.id)
    expect(values).not_to include(other_private.id)
    expect(selected).to eq(placed.id)
  end
end
