# frozen_string_literal: true

module BetterTogether
  class PeopleController < FriendlyResourceController # rubocop:todo Style/Documentation, Metrics/ClassLength
    include AppearancePreferenceParams

    before_action :set_person, only: %i[show edit update destroy]

    # GET /people
    def index
      @people = resource_collection
    end

    # GET /people/1
    def show
      load_profile_content_collections
      @github_integrations = @person.github_integrations.order(:handle).load
      load_calendar_collections
    end

    # GET /people/new
    def new
      @person = resource_class.new
      authorize_person
    end

    # POST /people
    def create # rubocop:todo Metrics/MethodLength
      @person = resource_class.new(person_params)
      authorize_person

      if @person.save
        redirect_to @person, only_path: true,
                             notice: t('flash.generic.created', resource: t('resources.person')),
                             status: :see_other
      else
        respond_to do |format|
          format.turbo_stream do
            render turbo_stream: turbo_stream.update(
              'form_errors',
              partial: 'layouts/better_together/errors',
              locals: { object: @person }
            )
          end
          format.html { render :new, status: :unprocessable_content }
        end
      end
    end

    # GET /people/1/edit
    def edit; end

    # PATCH/PUT /people/1
    # rubocop:disable-next Metrics/BlockLength
    def update # rubocop:todo Metrics/MethodLength, Metrics/AbcSize
      ActiveRecord::Base.transaction do
        # Ensure boolean toggles are respected even when unchecked ("0")
        toggles = {}
        person_params_raw = params[:person] || {}
        if person_params_raw.key?(:notify_by_email)
          toggles[:notify_by_email] = ActiveModel::Type::Boolean.new.cast(person_params_raw[:notify_by_email])
        end
        if person_params_raw.key?(:show_conversation_details)
          toggles[:show_conversation_details] = ActiveModel::Type::Boolean.new.cast(person_params_raw[:show_conversation_details])
        end
        if person_params_raw.key?(:notify_on_comments)
          toggles[:notify_on_comments] = ActiveModel::Type::Boolean.new.cast(person_params_raw[:notify_on_comments])
        end
        if person_params_raw.key?(:receive_messages_from_members)
          toggles[:receive_messages_from_members] = ActiveModel::Type::Boolean.new.cast(person_params_raw[:receive_messages_from_members])
        end

        if @person.update(person_params.merge(toggles))
          respond_to do |format|
            format.json do
              render json: {
                success: true,
                message: t('better_together.settings.index.preferences.saved')
              }
            end
            format.html do
              redirect_to @person, only_path: true,
                                   notice: t('flash.generic.updated', resource: t('resources.profile', default: t('resources.person'))), # rubocop:disable Layout/LineLength
                                   status: :see_other
            end
          end
        else
          respond_to do |format|
            format.json do
              render json: {
                success: false,
                errors: @person.errors.to_hash
              }, status: :unprocessable_entity
            end
            format.turbo_stream do
              render turbo_stream: turbo_stream.update(
                'form_errors',
                partial: 'layouts/better_together/errors',
                locals: { object: @person }
              )
            end
            format.html do
              flash.now[:alert] = 'Please address the errors below.'
              render :edit, status: :unprocessable_content
            end
          end
        end
      end
    end

    # DELETE /people/1
    def destroy
      @person.destroy
      redirect_to people_url, notice: t('flash.generic.destroyed', resource: t('resources.person')),
                              status: :see_other
    end

    protected

    def id_param
      params[:id] || params[:person_id]
    end

    def me?
      id_param == 'me'
    end

    def set_person
      @person = set_resource_instance
      preload_person_profile_associations
    end

    # Preload all associations accessed in the profile view to prevent N+1 queries.
    # person_platform_memberships and person_community_memberships each have their joinable
    # (Platform/Community), role, and attachments resolved in the view.
    def preload_person_profile_associations # rubocop:disable Metrics/MethodLength
      return unless @person

      ActiveRecord::Associations::Preloader.new(
        records: [@person],
        associations: {
          person_platform_memberships: {
            joinable: [:string_translations, { profile_image_attachment: :blob }],
            role: [:string_translations]
          },
          person_community_memberships: {
            joinable: [:string_translations, { profile_image_attachment: :blob }],
            role: [:string_translations]
          },
          agreement_participants: :agreement,
          contact_detail: %i[phone_numbers email_addresses website_links addresses social_media_accounts],
          person_platform_integrations: :platform
        }
      ).call
    end

    def set_resource_instance
      if me?
        @resource = helpers.current_person
      else
        # Avoid friendly_id history DB quirks by using Mobility translations or identifier first
        @resource = find_by_translatable(translatable_type: resource_class.name, friendly_id: id_param) ||
                    resource_class.find_by(identifier: id_param) ||
                    resource_class.find_by(id: id_param)

        render_not_found and return if @resource.nil?
      end

      @resource
    end

    # People cannot change their own visibility through the generic profile form or a crafted request.
    def person_params
      permitted = permitted_person_params
      own_profile = @person&.persisted? && @person == helpers.current_person
      own_profile ? permitted.except(:privacy) : permitted
    end

    def permitted_person_params
      params.require(:person).permit(
        :name, :description, :profile_image, :slug, :locale, :notify_by_email,
        :show_conversation_details, :notify_on_comments, :profile_image, :cover_image,
        :remove_profile_image, :remove_cover_image,
        *resource_class.permitted_attributes
      ).merge(appearance_params(@person))
    end

    def resource_class
      ::BetterTogether::Person
    end

    def resource_collection # rubocop:todo Metrics/MethodLength
      policy_scope(resource_class.with_translations.with_attached_profile_image.with_attached_cover_image.includes(
                     contact_detail: %i[phone_numbers email_addresses website_links addresses social_media_accounts],
                     person_platform_memberships: {
                       joinable: [:string_translations, { profile_image_attachment: :blob }],
                       role: [:string_translations]
                     },
                     person_community_memberships: {
                       joinable: [:string_translations, { profile_image_attachment: :blob }],
                       role: [:string_translations]
                     }
                   ))
    end

    def categorize_person_events(all_events = @person.all_calendar_events)
      @draft_events = all_events.select(&:draft?)
      @upcoming_events = all_events.select(&:upcoming?)
      @ongoing_events = all_events.select(&:ongoing?)
      @past_events = all_events.select(&:past?)
    end

    helper BetterTogether::PublicationsHelper

    PROFILE_TAB_PER_PAGE = 12

    def load_profile_content_collections
      @authored_pages         = load_authored_pages
      @contributed_pages      = load_contributed_pages
      @contributed_posts      = load_contributed_posts
      load_publication_credits
      @agreement_participants = load_agreement_participants
    end

    def load_authored_pages
      pages_for_profile(credit_shown(@person.authored_pages), page: params[:authored_pages_page])
    end

    def load_contributed_pages
      pages_for_profile(
        credit_shown(BetterTogether::Page.where(id: @person.contributed_pages.select(:id))),
        page: params[:contributed_pages_page]
      )
    end

    def load_contributed_posts
      posts_for_profile(
        credit_shown(BetterTogether::Post.where(id: @person.contributed_posts.select(:id))),
        page: params[:contributed_posts_page]
      )
    end

    def load_publication_credits
      records = shown_credit_records
      @contributed_issues = load_contributed_issues(records)
      @issue_credits = BetterTogether::PublicationCredits.new(@person, @contributed_issues, pundit_user)
      # Counts every visible credit, not only those on this page of the list.
      @credit_totals = BetterTogether::PublicationCredits.totals(records, @person) { true }
    end

    # Credited issues and articles the viewer may read and whose contributors may be shown.
    def shown_credit_records
      volume = [:platform, { publication: %i[community platform] }]
      preloads = {
        BetterTogether::PublicationIssue => [:platform, { volume: }],
        BetterTogether::PublicationArticle => [:platform, { issue: [:platform, { volume: }] }]
      }
      records = preloads.flat_map { |model, preload| policy_scope(model).where(id: credited_ids(model)).includes(preload).to_a }
      records.select { |record| helpers.contributor_display_visible_for?(record) }
    end

    # Issues with a shown credit, on the issue or on one of its articles.
    def load_contributed_issues(records)
      ids = records.map { |record| record.try(:publication_issue_id) || record.id }.uniq

      policy_scope(BetterTogether::PublicationIssue)
        .where(id: ids)
        .includes(:string_translations, :platform,
                  volume: [:platform, { publication: %i[community platform string_translations] }])
        .newest_first
        .page(params[:contributed_issues_page]).per(PROFILE_TAB_PER_PAGE)
    end

    def credited_ids(model)
      BetterTogether::Authorship.where(author: @person, authorable_type: model.name).select(:authorable_id)
    end

    # Listing a record credits the person with it, so others see only records that show their contributors.
    # Filtered before paginating, so the counts match what is listed.
    def credit_shown(scope)
      return scope if @person == helpers.current_person

      parents = %i[platform community].select { |name| scope.klass.reflect_on_association(name) }
      shown = policy_scope(scope).preload(*parents).to_a
                                 .select { |record| helpers.contributor_display_visible_for?(record) }
      scope.klass.where(id: shown.map(&:id))
    end

    def load_agreement_participants
      @person.agreement_participants
             .includes(:agreement)
             .page(params[:agreements_page])
             .per(PROFILE_TAB_PER_PAGE)
    end

    # Only for viewers who get the calendar tab: loading it can create the person's calendar.
    def load_calendar_collections
      @all_calendar_events = calendar_section_visible? ? person_calendar_events : []
      categorize_person_events(@all_calendar_events)
    end

    def person_calendar_events
      @person.preload_calendar_associations!
      @person.all_calendar_events
    end

    def calendar_section_visible?
      section = BetterTogether::ProfileSections.for(:person).find { |candidate| candidate.key == 'calendar' }
      section.present? && helpers.instance_exec(@person, &section.visible)
    end

    def pages_for_profile(scope, page: nil)
      policy_scope(scope)
        .includes(
          :string_translations,
          blocks: { background_image_file_attachment: :blob }
        )
        .page(page).per(PROFILE_TAB_PER_PAGE)
    end

    def posts_for_profile(scope, page: nil)
      policy_scope(scope)
        .includes(*BetterTogether::Post.card_render_includes)
        .page(page).per(PROFILE_TAB_PER_PAGE)
    end
  end
end
