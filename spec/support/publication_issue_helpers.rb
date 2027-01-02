# frozen_string_literal: true

# A published issue with a PDF, a credited contents list and a draft sibling.
module PublicationIssueHelpers
  def build_published_issue(platform: BetterTogether::Platform.find_by(host: true))
    community = create(:better_together_community, platform:, privacy: 'public')
    publication = create(:better_together_publication, community:, title: 'Field Notes', identifier: 'field-notes')
    volume = create(:better_together_publication_volume, publication:, number: 4, year: 2025)
    issue = create(:better_together_publication_issue, volume:, number: 2, title: 'Autumn issue',
                                                       upload: pdf_upload(platform, 'public'))
    create(:better_together_publication_issue, volume:, number: 3, title: 'Unreleased winter', published_at: nil)
    article = create(:better_together_publication_article, issue:, title: 'Chanterelle season', start_page: 3)
    writer = create(:better_together_person, platform:, name: 'Ann Writer', privacy: 'public')
    BetterTogether::Authorship.create!(authorable: article, author: writer, role: 'author')
    BetterTogether::Authorship.create!(authorable: issue, author: writer, role: 'cover_artist')
    { publication:, volume:, issue:, article:, writer: }
  end

  # Screenshots must not catch a tab pane part way through its fade.
  def disable_transitions
    page.execute_script("document.head.insertAdjacentHTML('beforeend', '<style>*{transition:none !important}</style>')")
  end

  # Makes the person a content manager of the publication's community.
  def make_content_manager(person, publication)
    BetterTogether::PersonCommunityMembership.create!(
      joinable: publication.community, member: person, status: 'active',
      role: BetterTogether::Role.find_default('community_organizer', platform: publication.community.platform)
    )
  end

  def pdf_upload(platform, privacy)
    upload = build(:better_together_upload, platform:, privacy:)
    upload.file.attach(io: StringIO.new(sample_pdf('Autumn issue')), filename: 'issue.pdf', content_type: 'application/pdf')
    upload.tap(&:save!)
  end
end

RSpec.configure { |config| config.include PublicationIssueHelpers }
