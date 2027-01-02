# frozen_string_literal: true

module BetterTogether
  # For the account menu: whether to offer the staff queue, and how much waits in it.
  module SupportHelper
    def support_staff?
      return @support_staff if defined?(@support_staff)

      @support_staff = current_person.present? && Current.platform.present? &&
                       current_person.permitted_to?('manage_platform_support', Current.platform)
    end

    def open_support_count
      # Asked twice per page: once for the menu's cache key and once inside it.
      @open_support_count ||= BetterTogether::SupportRequestPolicy::Scope
                              .new(current_user, BetterTogether::SupportRequest)
                              .handled.where(status: %w[open in_progress]).count
    end
  end
end
