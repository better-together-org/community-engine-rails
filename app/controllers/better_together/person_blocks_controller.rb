# frozen_string_literal: true

module BetterTogether
  class PersonBlocksController < ApplicationController # rubocop:todo Style/Documentation, Metrics/ClassLength
    include PerUserThrottling

    throttle_per_user :block_create, only: :create

    before_action :authenticate_user!
    before_action :set_person_block, only: :destroy
    after_action :verify_authorized

    def index # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
      authorize PersonBlock

      # AC-2.11: I can search through my blocked users by name and slug
      @blocked_people = helpers.current_person.blocked_people
      if params[:search].present?
        # Search by name and identifier - use simpler approach for debugging
        search_term = params[:search].strip

        # First, let's just search without any restrictions to see if we can find any matches
        all_matching_people = BetterTogether::Person.joins(:string_translations)
                                                    .where(
                                                      'mobility_string_translations.key = ? AND ' \
                                                      'mobility_string_translations.value ILIKE ?',
                                                      'name', "%#{search_term}%"
                                                    )

        # Also search by identifier
        identifier_matches = BetterTogether::Person.where(
          'better_together_people.identifier ILIKE ?',
          "%#{search_term}%"
        )

        # Get all matching person IDs
        all_matching_ids = (all_matching_people.pluck(:id) + identifier_matches.pluck(:id)).uniq

        # Filter blocked people to only include those matching the search
        @blocked_people = @blocked_people.where(id: all_matching_ids)
      end

      # AC-2.12: I can see when I blocked each user (provide person_blocks for timestamp info)
      @person_blocks = helpers.current_person.person_blocks.includes(:blocked)
      if params[:search].present?
        # Filter person_blocks by matching blocked person names - use same simplified approach
        search_term = params[:search].strip

        # Search for people by name in translations
        name_search = BetterTogether::Person.joins(:string_translations)
                                            .where(
                                              'mobility_string_translations.key = ? AND ' \
                                              'mobility_string_translations.value ILIKE ?',
                                              'name', "%#{search_term}%"
                                            )

        # Also search by identifier
        identifier_search = BetterTogether::Person.where(
          'better_together_people.identifier ILIKE ?',
          "%#{search_term}%"
        )

        # Get matching person IDs and filter person_blocks
        matching_person_ids = (name_search.pluck(:id) + identifier_search.pluck(:id)).uniq
        @person_blocks = @person_blocks.joins(:blocked)
                                       .where(better_together_people: { id: matching_person_ids })
      end

      # AC-2.15: I can see how many users I have blocked
      @blocked_count = @blocked_people.count
    end

    def new
      authorize PersonBlock
      @person_block = helpers.current_person.person_blocks.build
    end

    def create # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
  # rubocop:todo-next Layout/IndentationWidth
  @person_block = helpers.current_person.person_blocks.new(person_block_params)

  authorize @person_block # rubocop:todo Layout/IndentationConsistency

  respond_to do |format| # rubocop:todo Layout/IndentationConsistency
    if @person_block.save
      # AC-2.9: I receive confirmation when blocking/unblocking users
      flash[:notice] = t('better_together.person_blocks.notices.blocked')
      format.html { redirect_to person_blocks_path }
      format.turbo_stream do
        redirect_to person_blocks_path(locale: locale), status: :see_other
      end
    else
      flash[:alert] = @person_block.errors.full_messages.to_sentence
      format.html { redirect_to person_blocks_path }
      format.turbo_stream do
        render 'new', status: :unprocessable_entity
      end
    end
  end
    end

    def search
      authorize PersonBlock

      search_term = params[:q].to_s.strip
      blockable_people = find_blockable_people(search_term)
      people_data = format_people_for_select(blockable_people)

      render json: people_data
    end

    def destroy
      authorize @person_block
      @person_block.destroy

      respond_to do |format|
        # AC-2.9: I receive confirmation when blocking/unblocking users
        flash[:notice] = t('better_together.person_blocks.notices.unblocked')
        format.html { redirect_to person_blocks_path }
        format.turbo_stream do
          redirect_to person_blocks_path(locale: locale), status: :see_other
        end
      end
    end

    private

    def locale
      params[:locale] || I18n.default_locale
    end

    def set_person_block
      current_person = helpers.current_person
      return render_not_found unless current_person

      @person_block = current_person.person_blocks.find(params[:id])
    rescue ActiveRecord::RecordNotFound
      render_not_found
    end

    def person_block_params
      params.require(:person_block).permit(:blocked_id)
    end

    def find_blockable_people(search_term)
      current_person = helpers.current_person
      blockable_people = base_blockable_people_scope(current_person)

      return blockable_people unless search_term.present?

      filter_by_search_term(blockable_people, search_term)
    end

    # Conversation partners stay blockable even when their profile is not visible to you.
    def base_blockable_people_scope(current_person)
      visible_or_partnered_people
        .with_translations
        .where.not(id: current_person.id) # Can't block yourself
        .where.not(id: current_person.blocked_people.select(:id)) # Already blocked
    end

    def visible_or_partnered_people
      partners = BetterTogether::PersonPolicy::Scope.new(current_user, BetterTogether::Person).conversation_partners
      visible = policy_scope(BetterTogether::Person).reorder(nil).select(:id)

      BetterTogether::Person.where(id: visible).or(BetterTogether::Person.where(id: partners.select(:id)))
    end

    def filter_by_search_term(scope, search_term)
      search_pattern = "%#{search_term}%"
      scope.i18n.where(
        'mobility_string_translations.value ILIKE ?',
        search_pattern
      ).where(
        mobility_string_translations: { key: %w[name slug] }
      )
    end

    def format_people_for_select(people)
      people.limit(20).map do |person|
        {
          text: person.name, # This will be the display text
          value: person.id.to_s,
          data: {
            slug: person.slug
          }
        }
      end
    end
  end
end
