# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Support::InboundText do
  it 'keeps a sentence that merely ends in "wrote:"' do
    body = "On the form I wrote:\nmy old address"

    expect(described_class.written(body)).to eq(body)
  end

  it 'drops quoted messages introduced in the supported languages' do
    ['On Tue, 3 May 2026, Support wrote:', 'El 3 may 2026, Soporte escribió:',
     'Le 3 mai 2026, Aide a écrit :', 'вт, 3 трав. 2026 р. Підтримка пише:',
     '--- Mensaje original ---'].each do |marker|
      expect(described_class.written("Thanks.\n\n#{marker}\nOlder text")).to eq('Thanks.')
    end
  end

  it 'keeps an answer written below the quote' do
    body = "On 3 May 2026 Support wrote:\n> Try a reset\n\nThat worked."

    expect(described_class.written(body)).to include('That worked.')
    expect(described_class.written(body)).not_to include('Try a reset')
  end

  it 'never passes an unmarked older message off as the reply' do
    ["-----Original Message-----\nOlder text", "______________\nOlder text",
     "On 3 May 2026 Support wrote:\nOlder text"].each do |body|
      expect(described_class.written(body)).to eq('')
    end
  end

  it 'drops Ukrainian quotes with a short date or either verb ending' do
    ['10.01.24 14:00, Іван пише:', '10.01.2024, Іван написав(-ла):', '10.01.24, Іван написав(ла):'].each do |marker|
      expect(described_class.written("Thanks.\n\n#{marker}\nOlder text")).to eq('Thanks.')
    end
  end

  it 'keeps a Ukrainian sentence that mentions what was written' do
    body = "У 2 листі я написала таке:\nпароль не працює"

    expect(described_class.written(body)).to eq(body)
  end

  it 'keeps forwarded text in a new request' do
    body = "--- Original Message ---\nThe error I received"

    expect(described_class.written(body, reply: false)).to eq(body)
  end

  it 'keeps a long message with attachments short enough to save' do
    mail = Mail.new
    mail.attachments['shot.png'] = 'png'

    body = described_class.message_body('a' * 25_000, mail, reply: true)

    expect(body.length).to eq(BetterTogether::SupportMessage::MAX_BODY)
    expect(body).to end_with(I18n.t('better_together.support.email_attachments_dropped'))
  end

  it 'says when attachments were not kept' do
    mail = Mail.new
    mail.attachments['shot.png'] = 'png'

    expect(described_class.message_body('See attached', mail, reply: true))
      .to eq("See attached\n\n#{I18n.t('better_together.support.email_attachments_dropped')}")
  end
end
