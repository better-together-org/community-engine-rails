# frozen_string_literal: true

namespace :better_together do
  namespace :content_security do
    desc 'Release review records left waiting although their file already scanned clean'
    task release_clean_subjects: :environment do
      released = BetterTogether::ContentSecurity::Item.where(lifecycle_state: 'clean').find_each.sum do |item|
        BetterTogether::ContentSecurity::CleanSubjectRelease.call(item)
      end
      puts "Released #{released} review record(s)"
    end
  end
end
