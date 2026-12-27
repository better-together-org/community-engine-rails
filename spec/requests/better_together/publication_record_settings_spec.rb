# frozen_string_literal: true

require 'rails_helper'

# Profile credits and the issue file follow the record's current settings.
RSpec.describe 'Publication record settings', :no_auth do
  let(:locale) { I18n.default_locale }
  let!(:records) { build_published_issue }
  let(:publication) { records[:publication] }
  let(:issue) { records[:issue] }
  let(:upload) { issue.upload }

  describe 'a profile where contributor display is off' do
    before do
      publication.community.update!(contributors_display_visibility: 'off')
      get better_together.person_path(records[:writer], locale:)
    end

    it 'names neither the issue nor the article', :aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include('Chanterelle season')
      expect(response.body).not_to include('profile-publication-credit')
    end
  end

  describe 'the file of an open issue' do
    it 'stays public through an ordinary edit' do
      issue.update!(page_count: 12)
      expect(upload.reload.privacy).to eq('public')
    end

    it 'turns private with the issue' do
      issue.update!(privacy: 'private')
      expect(upload.reload.privacy).to eq('private')
    end

    it 'turns private when the issue is unpublished' do
      issue.update!(published_at: nil)
      expect(upload.reload.privacy).to eq('private')
    end

    it 'turns private when the closing save is followed by another in one transaction' do
      BetterTogether::PublicationIssue.transaction do
        issue.update!(privacy: 'private')
        issue.update!(page_count: 8)
      end
      expect(upload.reload.privacy).to eq('private')
    end

    it 'turns private even when the upload no longer validates' do
      allow_any_instance_of(BetterTogether::Upload).to receive(:update).and_return(false) # rubocop:disable RSpec/AnyInstance
      issue.update!(privacy: 'private')
      expect(BetterTogether::Upload.find(upload.id).privacy).to eq('private')
    end

    it 'turns private with the publication' do
      publication.update!(privacy: 'private')
      expect(upload.reload.privacy).to eq('private')
    end

    it 'turns private when the publication is removed' do
      id = upload.id
      publication.destroy!
      expect(BetterTogether::Upload.find(id).privacy).to eq('private')
    end

    it 'turns private when another file replaces it' do
      old = upload
      issue.update!(upload: pdf_upload(issue.platform, 'public'))
      expect(old.reload.privacy).to eq('private')
    end

    it 'stays public while a block on a public page offers it' do
      block = create(:content_file_download_block, upload_id: upload.id)
      create(:better_together_page, privacy: 'public', published_at: 1.day.ago).page_blocks.create!(block:)
      issue.update!(privacy: 'private')
      expect(upload.reload.privacy).to eq('public')
    end

    it 'turns private when the only block offering it is on an unpublished page' do
      block = create(:content_file_download_block, upload_id: upload.id)
      create(:better_together_page, privacy: 'public', published_at: nil).page_blocks.create!(block:)
      issue.update!(privacy: 'private')
      expect(upload.reload.privacy).to eq('private')
    end

    it 'stays public while another open issue uses it' do
      create(:better_together_publication_issue, volume: records[:volume], number: 9, upload:)
      issue.update!(privacy: 'private')
      expect(upload.reload.privacy).to eq('public')
    end
  end

  describe 'page pictures' do
    let!(:picture) { create(:better_together_publication_issue_page, issue:, number: 3) }
    let(:visible) do
      BetterTogether::PublicationIssuePagePolicy::Scope.new(nil, BetterTogether::PublicationIssuePage.all).resolve
    end

    it 'stay through an ordinary edit' do
      issue.update!(page_count: 12)
      expect(issue.pages.reload).to contain_exactly(picture)
    end

    it 'go when the file is taken off the issue' do
      issue.update!(upload: nil)
      expect(issue.pages.reload).to be_empty
    end

    it 'go when another file replaces it' do
      issue.update!(upload: pdf_upload(issue.platform, 'public'))
      expect(issue.pages.reload).to be_empty
    end

    it 'go when the file is deleted' do
      BetterTogether::Upload.find(upload.id).destroy!
      expect(issue.pages.reload).to be_empty
    end

    it 'stay when a first file is added' do
      bare = create(:better_together_publication_issue, volume: records[:volume], number: 9)
      kept = create(:better_together_publication_issue_page, issue: bare, number: 1)
      bare.update!(upload: pdf_upload(bare.platform, 'public'))
      expect(visible.where(publication_issue_id: bare.id)).to contain_exactly(kept)
    end
  end

  describe 'a volume cover' do
    let(:volume) { records[:volume] }

    it 'is served to a signed-out visitor' do
      volume.cover_image.attach(io: File.open(BetterTogether::Engine.root.join('spec/fixtures/files/publication_cover.png')),
                                filename: 'cover.png', content_type: 'image/png')
      get Rails.application.routes.url_helpers.rails_blob_path(volume.cover_image, only_path: true)
      follow_redirect! while response.redirect?
      expect(response).to have_http_status(:ok)
    end
  end
end
