# frozen_string_literal: true

FactoryBot.define do
  factory :better_together_publication, class: 'BetterTogether::Publication' do
    sequence(:title) { |n| "Field Notes #{n}" }
    sequence(:identifier) { |n| "field-notes-#{n}" }
    community { create(:better_together_community, privacy: 'public') }
    privacy { 'public' }
    published_at { 1.day.ago }
  end

  factory :better_together_publication_volume, class: 'BetterTogether::PublicationVolume' do
    publication { create(:better_together_publication) }
    sequence(:number) { |n| n }
    year { 2025 }
  end

  factory :better_together_publication_issue, class: 'BetterTogether::PublicationIssue' do
    volume { create(:better_together_publication_volume) }
    sequence(:number) { |n| n }
    sequence(:title) { |n| "Issue #{n}" }
    issue_date { Date.new(2025, 3, 1) }
    privacy { 'public' }
    published_at { 1.day.ago }
  end

  factory :better_together_publication_article, class: 'BetterTogether::PublicationArticle' do
    issue { create(:better_together_publication_issue) }
    sequence(:title) { |n| "Article #{n}" }
    sequence(:identifier) { |n| "article-#{n}" }
    start_page { 3 }
  end

  factory :better_together_publication_issue_page, class: 'BetterTogether::PublicationIssuePage' do
    issue { create(:better_together_publication_issue) }
    sequence(:number) { |n| n }
    image do
      Rack::Test::UploadedFile.new(BetterTogether::Engine.root.join('spec/fixtures/files/publication_cover.png'),
                                   'image/png')
    end
  end
end
