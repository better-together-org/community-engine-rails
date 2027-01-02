# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Comment do
  let(:post_record) { create(:post) }
  let(:first) { create(:comment, commentable: post_record, content: 'First') }

  it 'sends a live answer to the thread it belongs in', :aggregate_failures do
    answer = create(:comment, commentable: post_record, reply_to: first)

    expect(first.thread_stream_target).to eq(first.comments_stream_target)
    expect(answer.thread_stream_target).to eq(ActionView::RecordIdentifier.dom_id(first, :replies))
    BetterTogether::CommentAppendJob.perform_now(answer)
    sent = ActionCable.server.pubsub.broadcasts(post_record.to_gid_param).join
    expect(sent).to include(answer.thread_stream_target, ActionView::RecordIdentifier.dom_id(answer, :thread))
  end

  it 'never names the answered author in a live update' do
    answer = create(:comment, commentable: post_record, reply_to: first)

    BetterTogether::CommentAppendJob.perform_now(answer)

    sent = ActionCable.server.pubsub.broadcasts(post_record.to_gid_param).last
    expect(sent).not_to include(I18n.t('better_together.comments.in_reply_to', name: first.creator.name))
  end

  it 'refuses pictures and media that were not uploaded here', :aggregate_failures do
    remote = '<action-text-attachment content-type="image/png" url="https://elsewhere.example/p.png">' \
             '</action-text-attachment>'
    ['<div>hi<img src="https://elsewhere.example/p.png"></div>', remote].each do |html|
      expect(build(:comment, commentable: post_record, content: nil, rich_content: html)).not_to be_valid
    end
  end

  it 'does not mark a plain reply edited when the editor saves it unchanged' do
    first.update!(rich_content: '<div>First</div>')

    expect(first.reload.edited_at).to be_nil
  end

  describe 'a reported reply with a file' do
    let(:blob) do
      ActiveStorage::Blob.create_and_upload!(io: StringIO.new('picture'), filename: 'photo.png', content_type: 'image/png')
    end
    let(:reply) do
      attachment = %(<action-text-attachment sgid="#{blob.attachable_sgid}"></action-text-attachment>)
      create(:comment, commentable: post_record, content: nil, rich_content: "<div>Look</div>#{attachment}")
    end
    let(:safety_case) { create(:report, reportable: reply).safety_case }

    before { safety_case }

    it 'keeps the file on the safety case when the reply is removed', :aggregate_failures do
      reply.remove!

      expect(reply.reload.rich_content).to be_blank
      expect(safety_case.reload.evidence_files.blobs).to eq([blob])
      expect(safety_case.evidence.last['text']).to include('photo.png', blob.checksum)
    end

    it 'keeps the file when it is edited out' do
      reply.update!(rich_content: '<div>Nothing here</div>')

      expect(safety_case.reload.evidence_files.blobs).to eq([blob])
    end
  end

  it 'refuses to answer a reply from another discussion' do
    elsewhere = create(:comment, commentable: create(:post), content: 'Elsewhere')

    expect(build(:comment, commentable: post_record, reply_to: elsewhere)).not_to be_valid
  end

  it 'keeps the answer when the answered reply is destroyed' do
    answer = create(:comment, commentable: post_record, reply_to: first)
    first.destroy!

    expect(answer.reload.reply_to_id).to be_nil
  end

  it 'takes its plain words from the formatted text, and drops both when removed', :aggregate_failures do
    reply = create(:comment, commentable: post_record, content: nil, rich_content: '<div><strong>Bold</strong> words</div>')
    expect(reply.content).to eq('Bold words')

    reply.remove!
    expect(reply.reload.content).to be_blank
    expect(reply.rich_content).to be_blank
  end

  it 'carries formatting as HTML for seed packets' do
    copy = build(:comment, commentable: post_record, content: nil)
    copy.rich_content_html = '<div><em>Soft</em></div>'

    expect(copy.rich_content_html).to include('<em>Soft</em>')
  end
end
