# frozen_string_literal: true

module BetterTogether
  # Shared helper for the nested contribution assignment UI.
  module ContributionsHelper
    PERSON_AUTHOR_TYPE = 'BetterTogether::Person'
    ROBOT_AUTHOR_TYPE = 'BetterTogether::Robot'

    def contributions_fieldset(form:, record:)
      render 'better_together/shared/contributions_fields',
             form:,
             record:,
             contribution_records: record.contribution_records_for_form,
             new_contribution: BetterTogether::Authorship.new(
               authorable: record,
               author_type: PERSON_AUTHOR_TYPE,
               role: BetterTogether::Authorship::AUTHOR_ROLE,
               contribution_type: BetterTogether::Authorship::CONTENT_CONTRIBUTION
             ),
             person_options: contribution_person_options(record),
             robot_options: contribution_robot_options(record),
             role_options: contribution_role_options(record)
    end

    def contribution_options_json(options)
      options.map { |label, value| { text: label, value: value.to_s } }.to_json
    end

    def contribution_role_options(record)
      configured_roles = BetterTogether::Authorable::CONTRIBUTION_ROLE_CONFIG.values
      existing_roles = record.contribution_records_for_form.map(&:role)

      (configured_roles + existing_roles).uniq.map do |role|
        [record.contribution_role_label(role), role]
      end
    end

    # People the viewer may see or pick, plus those already credited so that saving the form does not drop them.
    def contribution_person_options(record)
      managed = BetterTogether::PersonPolicy::AssignableScope.new(current_user, BetterTogether::Person).resolve
      ids = [pickable_person_ids(policy_scope(BetterTogether::Person)), pickable_person_ids(managed),
             credited_contributor_ids(record)]
      people = ids.map { |set| BetterTogether::Person.where(id: set) }.reduce(:or)

      people.i18n.order(:name).map { |person| [person.select_option_title, person.id] }
    end

    def pickable_person_ids(scope)
      scope.except(:includes, :preload, :eager_load, :order).reselect(BetterTogether::Person.arel_table[:id])
    end

    def credited_contributor_ids(record)
      record.contribution_records_for_form
            .select { |contribution| contribution.author_type == PERSON_AUTHOR_TYPE }
            .map(&:author_id)
    end

    def contribution_robot_options(record)
      BetterTogether::Robot.available_for_platform(record.platform || Current.platform)
                           .map { |robot| [robot.select_option_title, robot.id] }
    end
  end
end
