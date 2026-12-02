# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::StepProgressHelper do
  let(:steps) { [{ key: :one, label: 'One' }, { key: :two, label: 'Two' }, { key: :three, label: 'Three' }] }

  def render_bar(**)
    Capybara.string(helper.step_progress(steps:, nav_label: 'Steps', id: 'bar', **))
  end

  describe '#step_progress_states' do
    it 'marks earlier steps done, the current one current and later ones upcoming' do
      states = helper.step_progress_states(steps:, current: :two).map { |step| step[:state] }
      expect(states).to eq(%w[done current upcoming])
    end

    it 'marks nothing current for an unknown step' do
      states = helper.step_progress_states(steps:, current: :nope).map { |step| step[:state] }
      expect(states).to eq(%w[upcoming upcoming upcoming])
    end

    it 'ticks only the listed steps when a flow passes them' do
      states = helper.step_progress_states(steps:, current: :three, completed: [:one]).map { |step| step[:state] }
      expect(states).to eq(%w[done upcoming current])
    end
  end

  describe '#step_progress' do
    it 'renders a labelled nav with the current step marked and a progress bar' do
      page = render_bar(current: :two)

      expect(page).to have_css('nav#bar[aria-label="Steps"]')
      expect(page).to have_css('li[aria-current="step"]', text: 'Two', count: 1)
      expect(page).to have_css('.progress-bar[role="progressbar"][aria-valuenow="67"]', text: 'Step 2 of 3')
    end

    it 'says aloud which steps are done' do
      expect(render_bar(current: :three)).to have_css('li.step-progress-done .visually-hidden', text: 'completed', count: 2)
    end

    it 'renders nothing without steps' do
      expect(helper.step_progress(steps: [], current: :one, nav_label: 'Steps', id: 'bar')).to be_nil
    end
  end
end
