# frozen_string_literal: true

require 'rails_helper'

# Anything that shows a person to someone else asks PersonIdentity first. A new direct read of a
# name, handle, email or photo fails here: route it through the resolver, or add it with a reason.
RSpec.describe 'Person identity guard' do # rubocop:disable RSpec/DescribeClass
  let(:direct_read) do
    /\b(creator|author|person|sender|inviter|invitee|actor|host|contributor|member|participant|agent|
        attendee|requestor|reporter|owner)s?(&?\.)
        (name|identifier|handle|slug|select_option_title|email|profile_image_url)\b|
     participants\.map\(&:name\)/x
  end

  let(:roots) do
    %w[app/views app/helpers app/controllers app/mailers app/tools app/resources app/notifiers app/services/better_together/calendar_export]
  end

  let(:allowed) { YAML.load_file(BetterTogether::Engine.root.join('spec/guards/person_identity_allowlist.yml')) }

  def relative(file)
    file.delete_prefix("#{BetterTogether::Engine.root}/")
  end

  it 'has no unreviewed direct read of a person (AC-V15, AC-V18)' do
    files = roots.flat_map { |root| Dir[BetterTogether::Engine.root.join(root, '**/*.{rb,erb}')] }
    found = files.to_h { |file| [relative(file), File.readlines(file).grep(direct_read).map(&:strip)] }

    expect(found.reject { |_file, lines| lines.empty? }).to eq(allowed.transform_values { |entry| entry.fetch('lines') })
  end
end
