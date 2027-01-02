# frozen_string_literal: true

namespace :better_together do
  namespace :support do
    desc 'Add the support links to every platform that already has navigation (safe to run again)'
    task install_navigation: :environment do
      BetterTogether::Platform.find_each do |platform|
        BetterTogether::Support::NavigationInstaller.call(platform)
      end
    end
  end
end
