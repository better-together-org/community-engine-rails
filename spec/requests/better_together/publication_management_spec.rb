# frozen_string_literal: true

require 'rails_helper'

# AC-P4 (one form), AC-P5 (clear errors, nothing lost), AC-P6 (refused for others), AC-P9, AC-P10.
RSpec.describe 'Publication management' do
  let(:locale) { I18n.default_locale }
  let!(:records) { build_published_issue }
  let(:publication) { records[:publication] }
  let(:volume) { records[:volume] }
  let(:issue) { records[:issue] }
  let(:host) { BetterTogether::Platform.find_by(host: true) }
  let(:editor) { create(:better_together_user, :confirmed) }
  let(:writer) { records[:writer] }

  def sign_in_editor(of: publication.community, agreed: true)
    BetterTogether::PersonCommunityMembership.create!(
      joinable: of, member: editor.person, status: 'active',
      role: BetterTogether::Role.find_default('community_organizer', platform: host)
    )
    grant_content_publishing_agreement(editor.person) if agreed
    logout
    login(editor.email, editor.password)
  end

  def pdf(name = 'new.pdf', body = sample_pdf)
    Rack::Test::UploadedFile.new(StringIO.new(body), 'application/pdf', original_filename: name)
  end

  def issues_path = better_together.publication_issues_path('field-notes', 4, locale:)

  def new_issue_params(overrides = {})
    { publication_issue: {
      number: 7, title: 'Winter issue', privacy: 'public', published_at: 1.hour.ago, file: pdf,
      articles_attributes: {
        '0' => { title: 'Morels in spring', start_page: 2, position: 0, contributions_attributes: {
          '0' => { author_type: 'BetterTogether::Person', author_id: writer.id, role: 'author',
                   contribution_type: 'content', pages: '2-4' }
        } },
        '1' => { title: '', start_page: '', position: 1 }
      }
    }.merge(overrides) }
  end

  it 'adds an issue with its file and contents, crediting only those named (AC-P4, AC-P9)' do
    sign_in_editor

    post issues_path, params: new_issue_params

    created = volume.issues.find_by!(number: 7)
    expect(response).to redirect_to(better_together.publication_issue_path('field-notes', 4, 7, locale:))
    expect(created.upload).to have_attributes(privacy: 'public', creator_id: editor.person.id, platform_id: host.id)
    expect(created.articles.map(&:title)).to eq(['Morels in spring'])
    expect(created.articles.first.contributions.map { |c| [c.author_id, c.role, c.details['pages']] })
      .to eq([[writer.id, 'author', '2-4']])
    expect(created.contributions).to be_empty
  end

  it 'keeps what was typed and the sent file when something is wrong (AC-P5)' do
    sign_in_editor

    post issues_path, params: new_issue_params(number: 2)

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include('Winter issue', 'Morels in spring')
    kept = BetterTogether::Upload.find_by!(creator: editor.person)
    selected = "select[name='publication_issue[upload_id]'] option[selected][value='#{kept.id}']"
    expect(Nokogiri::HTML(response.body).css(selected)).to be_one
  end

  it 'refuses a file that is not a PDF' do
    sign_in_editor

    post issues_path, params: new_issue_params(file: pdf('fake.pdf', 'just text'))

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include(I18n.t('better_together.publications.form.not_a_pdf'))
    expect(volume.issues.where(number: 7)).to be_empty
  end

  it "refuses someone else's private file" do
    sign_in_editor
    hidden = pdf_upload(host, 'private')

    post issues_path, params: new_issue_params(file: nil, upload_id: hidden.id)

    expect(response).to have_http_status(:unprocessable_content)
    expect(volume.issues.where(number: 7)).to be_empty
  end

  it 'warns when a public issue points at a file readers cannot open' do
    sign_in_editor

    patch better_together.publication_issue_path('field-notes', 4, 2, locale:),
          params: { publication_issue: { file: pdf, privacy: 'public' } }
    BetterTogether::Upload.where(id: issue.reload.upload_id).update_all(privacy: 'private')
    patch better_together.publication_issue_path('field-notes', 4, 2, locale:),
          params: { publication_issue: { page_count: 12 } }

    expect(flash[:warning]).to eq(I18n.t('better_together.publications.form.file_not_public'))
  end

  it 'reports a contributor row with nobody picked instead of failing (AC-P5)' do
    sign_in_editor
    row = { title: 'Boletes', contributions_attributes: { '0' => { author_type: 'BetterTogether::Person',
                                                                   author_id: '', role: 'author' } } }

    post issues_path, params: new_issue_params(articles_attributes: { '0' => row })

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include('Boletes')
  end

  it 'offers a platform manager elsewhere only what they may do (AC-P6)' do
    manager = create(:better_together_user, :confirmed, :platform_manager)
    logout
    login(manager.email, manager.password)

    get better_together.publication_volume_path('field-notes', 4, locale:)

    links = Nokogiri::HTML(response.body).css('.publication-actions a').map { |a| a['href'] }
    expect(links).to include(a_string_ending_with('/volumes/4/edit'))
    expect(links).not_to include(a_string_ending_with('/issues/new'))
  end

  it 'keeps contributor rows when the save fails (AC-P5)' do
    sign_in_editor

    post issues_path, params: new_issue_params(number: 2)

    rows = Nokogiri::HTML(response.body).css('.publication-article-row .contribution-entry')
    expect(rows.css("option[selected][value='#{writer.id}']")).not_to be_empty
    expect(rows.css("input[value='2-4']")).to be_one
  end

  it 'shows the form again when a cover image was chosen and something is wrong' do
    sign_in_editor
    image = Rack::Test::UploadedFile.new(StringIO.new("\x89PNG\r\n\x1a\n".b), 'image/png', original_filename: 'c.png')

    post issues_path, params: new_issue_params(number: 2, cover_image: image)

    expect(response).to have_http_status(:unprocessable_content)
  end

  it 'keeps the file of an unpublished issue private' do
    sign_in_editor

    post issues_path, params: new_issue_params(published_at: '')

    expect(volume.issues.find_by!(number: 7).upload.privacy).to eq('private')
    expect(flash[:warning]).to be_present
  end

  it 'keeps the file private while the publication itself is not open' do
    sign_in_editor
    records[:publication].update!(privacy: 'private')

    post issues_path, params: new_issue_params

    expect(volume.issues.find_by!(number: 7).upload.privacy).to eq('private')
  end

  it 'opens the file when a failed attempt is corrected and sent again' do
    sign_in_editor
    post issues_path, params: new_issue_params(number: 2)
    kept = Nokogiri::HTML(response.body).at_css('input[name="publication_issue[sent_upload_id]"]')['value']

    post issues_path, params: new_issue_params(file: nil, upload_id: kept, sent_upload_id: kept)

    expect(volume.issues.find_by!(number: 7).upload).to have_attributes(id: kept, privacy: 'public')
  end

  it 'does not move a contents row to another issue' do
    sign_in_editor
    article = records[:article]
    other = create(:better_together_publication_issue, volume:, number: 9)

    patch better_together.publication_issue_path('field-notes', 4, 2, locale:),
          params: { publication_issue: { articles_attributes: { '0' => { id: article.id, publication_issue_id: other.id } } } }

    expect(article.reload.publication_issue_id).to eq(records[:issue].id)
  end

  it 'makes a file public only when asked to' do
    sign_in_editor
    post issues_path, params: new_issue_params(privacy: 'private')
    created = volume.issues.find_by!(number: 7)
    edit = better_together.publication_issue_path('field-notes', 4, 7, locale:)

    patch edit, params: { publication_issue: { privacy: 'public' } }
    expect(created.upload.reload.privacy).to eq('private')
    expect(flash[:warning]).to be_present

    patch edit, params: { publication_issue: { privacy: 'public', make_file_public: '1' } }
    expect(created.upload.reload.privacy).to eq('public')
  end

  it 'keeps the file private while the issue is not yet published, even when asked' do
    sign_in_editor
    post issues_path, params: new_issue_params(privacy: 'private')
    created = volume.issues.find_by!(number: 7)

    patch better_together.publication_issue_path('field-notes', 4, 7, locale:),
          params: { publication_issue: { privacy: 'public', published_at: '', make_file_public: '1' } }

    expect(created.reload.published_at).to be_nil
    expect(created.upload.reload.privacy).to eq('private')
    expect(flash[:warning]).to be_present
  end

  it 'leaves the publishing time alone when the date field is sent back unchanged' do
    sign_in_editor
    issue = records[:issue]
    issue.update_columns(published_at: Time.zone.parse('2025-03-04 10:15:42'))
    get better_together.edit_publication_issue_path('field-notes', 4, 2, locale:)
    shown = Nokogiri::HTML(response.body).at_css('#publication_issue_published_at')['value']

    patch better_together.publication_issue_path('field-notes', 4, 2, locale:),
          params: { publication_issue: { published_at: shown, page_count: 12 } }

    expect(issue.reload.page_count).to eq(12)
    expect(issue.published_at.sec).to eq(42)
  end

  it 'edits and removes contents rows' do
    sign_in_editor

    patch better_together.publication_issue_path('field-notes', 4, 2, locale:), params: { publication_issue: {
      articles_attributes: { '0' => { id: records[:article].id, _destroy: '1' } }
    } }

    expect(issue.articles.reload).to be_empty
  end

  it 'manages publications and volumes' do
    sign_in_editor

    post better_together.publications_path(locale:), params: { publication: {
      community_id: publication.community_id, title_en: 'Spore Print', privacy: 'public'
    } }
    created = BetterTogether::Publication.i18n.find_by!(title: 'Spore Print')
    expect(created.contributions).to be_empty

    post better_together.publication_volumes_path(created.identifier, locale:),
         params: { publication_volume: { number: 1, year: 2026 } }
    expect(created.volumes.pluck(:number)).to eq([1])

    patch better_together.publication_volume_path(created.identifier, 1, locale:),
          params: { publication_volume: { year: 2027 } }
    expect(created.volumes.first.year).to eq(2027)

    delete better_together.publication_path(created.identifier, locale:)
    expect(BetterTogether::Publication.where(id: created.id)).to be_empty
  end

  it 'refuses a signed-in person who does not manage the community (AC-P6)' do
    sign_in_editor(of: create(:better_together_community, privacy: 'public'))

    get better_together.edit_publication_issue_path('field-notes', 4, 2, locale:)
    expect(response).to have_http_status(:redirect)

    post issues_path, params: new_issue_params
    patch better_together.publication_path('field-notes', locale:), params: { publication: { title_en: 'Taken' } }
    delete better_together.publication_volume_path('field-notes', 4, locale:)

    expect(volume.reload.issues.where(number: 7)).to be_empty
    expect(publication.reload.title).to eq('Field Notes')
  end

  it 'cannot create a publication for a community the person does not manage (AC-P6)' do
    sign_in_editor(of: create(:better_together_community, privacy: 'public'))

    post better_together.publications_path(locale:), params: { publication: {
      community_id: publication.community_id, title_en: 'Intruder', privacy: 'public'
    } }

    expect(BetterTogether::Publication.i18n.where(title: 'Intruder')).to be_empty
  end

  it 'offers no forms or links to a signed-out visitor' do
    logout

    get better_together.publication_issue_path('field-notes', 4, 2, locale:)
    expect(response.body).not_to include('publication-actions')
    expect { post issues_path, params: new_issue_params }.to raise_error(ActionController::RoutingError)
  end

  it 'asks for the publishing agreement before starting a new issue' do
    BetterTogether::Agreement.find_or_create_by!(identifier: BetterTogether::PublicVisibilityGate::AGREEMENT_IDENTIFIER)
    sign_in_editor(agreed: false)

    get better_together.new_publication_issue_path('field-notes', 4, locale:)

    expect(response).to have_http_status(:redirect)
    expect(response.location).to include('agreement')
  end
end
