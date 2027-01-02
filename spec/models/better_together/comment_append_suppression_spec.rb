# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Comment do
  include ActiveJob::TestHelper

  it 'queues no live append while broadcasts are suppressed, as during planting' do
    post = create(:better_together_post)

    expect do
      described_class.suppressing_turbo_broadcasts { create(:comment, commentable: post) }
    end.not_to have_enqueued_job(BetterTogether::CommentAppendJob)
    expect { create(:comment, commentable: post) }
      .to have_enqueued_job(BetterTogether::CommentAppendJob)
  end
end
