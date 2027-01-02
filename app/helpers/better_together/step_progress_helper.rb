# frozen_string_literal: true

module BetterTogether
  # A "Step X of Y" progress indicator for any multi-step flow: a labelled list of steps with the
  # current one marked, finished ones ticked and the rest muted, above a progress bar.
  #
  #   step_progress(steps: [{ key: :review, label: 'Review' }, ...], current: :review,
  #                 nav_label: 'Checkout steps', id: 'billing-checkout-progress')
  module StepProgressHelper
    STEP_STATE_CLASSES = { 'done' => 'text-success', 'current' => 'fw-bold text-primary', 'upcoming' => 'text-body-secondary' }.freeze

    # `steps` is [{ key:, label: }] in order. Steps before `current` are done, unless `completed` lists the keys to
    # tick (a flow that can skip a step passes it). An unknown `current` marks nothing current.
    def step_progress(steps:, current:, nav_label:, id:, completed: nil)
      states = step_progress_states(steps:, current:, completed:)
      return if states.empty?

      position = states.index { |step| step[:state] == 'current' }
      shown = position ? position + 1 : states.count { |step| step[:state] == 'done' }
      tag.nav(id:, class: 'step-progress mb-4', aria: { label: nav_label }) do
        safe_join([step_progress_list(states), step_progress_bar(shown, states.size)])
      end
    end

    # [{ key:, label:, state: 'done' | 'current' | 'upcoming' }], one per step.
    def step_progress_states(steps:, current:, completed: nil)
      at = steps.index { |step| step[:key].to_s == current.to_s }
      ticked = completed&.map(&:to_s)
      steps.each_with_index.map do |step, index|
        { key: step[:key], label: step[:label], state: step_state(index, at, ticked&.include?(step[:key].to_s)) }
      end
    end

    private

    # `ticked` is nil when the flow does not say which steps are done: every step before the current one is.
    def step_state(index, current_index, ticked)
      return 'current' if index == current_index
      return 'done' if ticked.nil? ? current_index && index < current_index : ticked

      'upcoming'
    end

    def step_progress_list(states)
      tag.ol(class: 'list-unstyled d-flex flex-wrap column-gap-3 row-gap-1 justify-content-between small mb-2') do
        safe_join(states.map { |step| step_progress_item(step) })
      end
    end

    def step_progress_item(step)
      tag.li(class: ['step-progress-step', "step-progress-#{step[:state]}", STEP_STATE_CLASSES.fetch(step[:state])],
             id: "step-progress-#{step[:key]}", aria: { current: ('step' if step[:state] == 'current') }) do
        safe_join([step[:label], (step_progress_done_note if step[:state] == 'done')])
      end
    end

    def step_progress_done_note
      tag.span(" (#{t('better_together.shared.step_progress.completed')})", class: 'visually-hidden')
    end

    def step_progress_bar(shown, total)
      percent = (shown * 100.0 / total).round
      text = t('better_together.shared.step_progress.step', current: shown, total:)
      tag.div(class: 'progress') do
        tag.div(text, class: 'progress-bar', role: 'progressbar', style: "width: #{percent}%;",
                      aria: { valuenow: percent, valuemin: 0, valuemax: 100, label: text })
      end
    end
  end
end
