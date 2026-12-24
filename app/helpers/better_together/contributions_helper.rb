# frozen_string_literal: true

module BetterTogether
  # Shared helper for the nested contribution assignment UI.
  module ContributionsHelper
    PERSON_AUTHOR_TYPE = 'BetterTogether::Person'
    ROBOT_AUTHOR_TYPE = 'BetterTogether::Robot'

    def contributions_fieldset(form:, record:, fieldset_id: nil)
      render 'better_together/shared/contributions_fields',
             form:,
             record:,
             fieldset_id: fieldset_id || dom_id(record, :contributors),
             contribution_records: record.contribution_records_for_form,
             new_contribution: BetterTogether::Authorship.new(
               authorable: record,
               author_type: PERSON_AUTHOR_TYPE,
               role: BetterTogether::Authorship::AUTHOR_ROLE,
               contribution_type: BetterTogether::Authorship::CONTENT_CONTRIBUTION
             ),
             robot_options: contribution_robot_options(record),
             role_options: contribution_role_options(record)
    end

    def contribution_role_options(record)
      configured_roles = record.class.contribution_roles
      existing_roles = record.contribution_records_for_form.map(&:role)

      (configured_roles + existing_roles).uniq.map do |role|
        [record.contribution_role_label(role), role]
      end
    end

    def contribution_robot_options(record)
      BetterTogether::Robot.available_for_platform(record.platform || Current.platform)
                           .map { |robot| [robot.select_option_title, robot.id] }
    end
  end
end
