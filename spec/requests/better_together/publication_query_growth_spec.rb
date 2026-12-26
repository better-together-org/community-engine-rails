# frozen_string_literal: true

require 'rails_helper'

# The publication pages must not run more queries for each volume, issue or article listed.
RSpec.describe 'Publication page queries', :no_auth do
  let(:locale) { I18n.default_locale }
  let!(:records) { build_published_issue }
  let(:publication) { records[:publication] }
  let(:issue) { records[:issue] }
  let(:writer) { records[:writer] }

  def query_count(path)
    get path # warms settings and navigation
    Rails.cache.clear
    count = 0
    counter = ->(*, payload) { count += 1 unless %w[SCHEMA TRANSACTION CACHE].include?(payload[:name]) }
    ActiveSupport::Notifications.subscribed(counter, 'sql.active_record') { get path }
    expect(response).to have_http_status(:ok)
    count
  end

  def add_records(numbers)
    numbers.each { |number| add_record(number) }
  end

  def add_record(number)
    create(:better_together_publication_volume, publication:, number: number + 10)
    create(:better_together_publication, community: publication.community)
    create(:better_together_publication_issue_page, issue:, number:)
    [issue, edited_issue(number)].each { |listed| credit_article(listed, number) }
  end

  def edited_issue(number)
    other = create(:better_together_publication_issue, volume: issue.volume, number:, upload: issue.upload)
    BetterTogether::Authorship.create!(authorable: other, author: writer, role: 'editor')
    other
  end

  def credit_article(listed, start_page)
    article = create(:better_together_publication_article, issue: listed, start_page:)
    BetterTogether::Authorship.create!(authorable: article, author: writer, role: 'author')
  end

  def page_paths
    base = "/#{locale}/publications/#{publication.identifier}"
    ["/#{locale}/publications", base, "#{base}/volumes/4", "#{base}/volumes/4/issues/2",
     better_together.person_path(writer, locale:)]
  end

  def counts = page_paths.map { |path| query_count(path) }

  it 'does not grow with the number of records' do
    add_records(11..13)
    before = counts
    add_records(14..19)

    # A little slack for paging and neighbour links.
    counts.zip(before).each { |after, was| expect(after).to be <= was + 3 }
  end
end
