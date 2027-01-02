# frozen_string_literal: true

module BetterTogether
  class PlatformsController < FriendlyResourceController # rubocop:todo Style/Documentation, Metrics/ClassLength
    # #new builds an external platform and authorizes that itself; the inherited
    # check would authorize a blank internal Platform (create_platform) instead.
    skip_before_action :authorize_resource, only: :new
    before_action :set_platform, only: %i[show edit update destroy available_people theme_dark seed_export seed_download]
    before_action :authorize_platform, only: %i[show edit update destroy available_people]
    before_action :authorize_seed_export, only: %i[seed_export seed_download]
    before_action -> { require_second_factor_enrolment(@platform) },
                  only: %i[edit update destroy seed_export seed_download]
    after_action :verify_authorized, except: :index

    # GET /platforms
    def index
      # @platforms = ::BetterTogether::Platform.all
      # authorize @platforms
      authorize ::BetterTogether::Platform
      @platforms = policy_scope(::BetterTogether::Platform.with_translations
                                                          .with_attached_profile_image
                                                          .with_attached_cover_image)
    end

    # GET /platforms/1
    def show
      authorize @platform
      # Preload memberships with policy scope applied to prevent N+1 queries in view
      # Include comprehensive associations for members and roles to eliminate N+1 queries
      @platform_memberships = policy_scope(@platform.memberships_with_associations)
      load_platform_connections if policy(::BetterTogether::PlatformConnection).index?
      load_safety_review_summary if show_safety_review?
      load_current_person_platform_memberships
    end

    # GET /platforms/:id/theme_dark?theme[primary]=...
    # Dark tokens derived from the given light tokens, for the settings preview. Read only.
    # Queues a full export; the platform page shows progress and then offers the download.
    def seed_export
      @platform.update_column(:settings, (@platform.settings || {}).merge('seed_export' => { 'status' => 'queued' })) # rubocop:disable Rails/SkipsModelValidations
      BetterTogether::Seeds::ExportJob.perform_later(@platform.id)
      redirect_to platform_path(@platform, anchor: 'seed-export'), notice: t('platforms.seed_export.started'), status: :see_other
    end

    def seed_download
      state = BetterTogether::Seeds::ExportJob.state(@platform)
      path = state && state[:status] == 'completed' && BetterTogether::Seeds::ExportJob.directory(@platform).join(File.basename(state[:file].to_s))
      return render_not_found unless path&.file?

      send_file path, type: 'application/gzip', disposition: 'attachment'
    end

    def theme_dark
      authorize @platform, :update?
      config = ::BetterTogether::PlatformThemeConfig.new(params.fetch(:theme, {}).permit(*::BetterTogether::PlatformThemeConfig::KEYS))
      render json: { tokens: config.dark_values, low_contrast: config.low_contrast_pairs_dark.map(&:first) }
    end

    # GET /platforms/:id/available_people
    def available_people # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
      authorize @platform

      people = ::BetterTogether::Person
               .joins(:user)
               .where.not(better_together_users: { email: nil })
               .where.not(better_together_users: { confirmed_at: nil })
               .i18n

      # Apply search filter if present
      if params[:search].present?
        search_term = params[:search].strip
        people = people.joins(:string_translations)
                       .where(
                         'mobility_string_translations.value ILIKE ? AND mobility_string_translations.key IN (?)',
                         "%#{search_term}%",
                         %w[name]
                       )
                       .limit(20)
      else
        # When no search term, show first 5 results for initial load
        people = people.limit(5)
      end

      formatted_people = people.map do |person|
        { value: person.id, text: person.select_option_title }
      end

      render json: formatted_people
    end

    # GET /platforms/new (unrouted: disabled until platform provisioning is settled)
    def new
      @platform = ::BetterTogether::FederatedPlatform.new(locality: 'remote')
      authorize @platform
    rescue Pundit::NotAuthorizedError
      render_not_found
    end

    def edit
      authorize @platform
    end

    # POST /platforms
    def create # rubocop:todo Metrics/MethodLength, Metrics/AbcSize
      @platform = platform_class_for(platform_create_params).new(platform_create_params)
      authorize_platform

      if @platform.save
        redirect_to @platform, notice: t('flash.generic.created', resource: t('resources.platform')),
                               status: :see_other
      else
        respond_to do |format|
          format.turbo_stream do
            render turbo_stream: turbo_stream.update(
              'form_errors',
              partial: 'layouts/better_together/errors',
              locals: { object: @platform }
            )
          end
          format.html { render :new, status: :unprocessable_content }
        end
      end
    rescue Pundit::NotAuthorizedError
      render_not_found
    end

    # PATCH/PUT /platforms/1
    def update # rubocop:todo Metrics/MethodLength
      authorize @platform
      if @platform.update(platform_params)
        redirect_to @platform, notice: t('flash.generic.updated', resource: t('resources.platform')), status: :see_other
      else
        respond_to do |format|
          format.turbo_stream do
            render turbo_stream: turbo_stream.update(
              'form_errors',
              partial: 'layouts/better_together/errors',
              locals: { object: @platform }
            )
          end
          format.html { render :edit, status: :unprocessable_content }
        end
      end
    end

    # DELETE /platforms/1
    def destroy
      authorize @platform
      @platform.destroy
      redirect_to platforms_url, notice: t('flash.generic.destroyed', resource: t('resources.platform')),
                                 status: :see_other
    end

    private

    def set_platform
      @platform = set_resource_instance
    end

    # Registering a remote peer builds a FederatedPlatform; anything else is a hosted platform.
    def platform_class_for(attributes)
      if attributes[:locality].to_s == 'remote'
        ::BetterTogether::FederatedPlatform
      else
        ::BetterTogether::HostedPlatform
      end
    end

    def platform_create_params
      params.require(:platform).permit(:identifier, :host_url, :time_zone, :locality, *locale_attributes)
    end

    def platform_params # rubocop:todo Metrics/MethodLength
      permitted_attributes = %i[
        slug host_url time_zone privacy logo remove_logo header_banner remove_header_banner favicon remove_favicon dark_logo remove_dark_logo
      ] + [{ theme: BetterTogether::PlatformThemeConfig::KEYS }]
      css_block_attrs = [{ css_block_attributes: %i[id type identifier] +
        BetterTogether::Content::Css.extra_permitted_attributes +
        BetterTogether::Content::Css.localized_attribute_list }]

      permitted = params.require(:platform).permit(
        permitted_attributes,
        *settings_attributes,
        *locale_attributes,
        *css_block_attrs,
        *BetterTogether::PlatformContentSlots.permitted_attributes
      )
      restrict_quota_default_limits(permitted)
    end

    # Byte quotas may only be set to a listed decimal storage step (or the configured default).
    def restrict_quota_default_limits(permitted)
      return permitted unless permitted.key?(:quota_default_limits)

      permitted[:quota_default_limits] =
        BetterTogether::Quotas::Defaults.restrict_to_storage_steps(permitted[:quota_default_limits].to_h)
      permitted
    end

    def authorize_seed_export
      authorize @platform, :export_seed?
    end

    # Adds a policy check for the platform
    def authorize_platform
      authorize @platform
    end

    def load_current_person_platform_memberships
      return unless helpers.current_person

      memberships = @platform.person_platform_memberships.includes(:role)
      @current_person_platform_memberships = memberships.where(member: helpers.current_person)
                                                        .order(Arel.sql("CASE WHEN status = 'active' THEN 0 ELSE 1 END"),
                                                               :created_at)
    end

    def locale_attributes
      localized_attributes = BetterTogether::Platform.mobility_attributes.map do |attribute|
        I18n.available_locales.map do |locale|
          :"#{attribute}_#{locale}"
        end
      end

      localized_attributes.flatten
    end

    def settings_attributes
      scalar_settings_attributes + csp_array_attributes
    end

    def scalar_settings_attributes # rubocop:disable Metrics/MethodLength
      %i[
        requires_invitation
        require_manager_second_factor
        redirect_secondary_domains
        allow_membership_requests
        allow_user_themes
        identity_provider_enabled
        contributors_display_visibility
        software_variant
        network_visibility
        connection_bootstrap_state
        federation_protocol
        oauth_issuer_url
      ] + [
        { feature_gate_rollouts: {} },
        { quota_default_limits: {} },
        { integration_settings: {} }
      ]
    end

    def csp_array_attributes
      %i[
        csp_frame_ancestors_text
        csp_frame_src_text
        csp_img_src_text
        csp_script_src_text
        csp_connect_src_text
      ].map { |attribute| { attribute => [] } }
    end

    def resource_class
      ::BetterTogether::Platform
    end

    def resource_collection # rubocop:todo Metrics/MethodLength
      # Comprehensive eager loading to prevent N+1 queries across all platform associations
      resource_class.includes(
        # Platform's own translations and attachments
        :string_translations,
        :text_translations,
        cover_image_attachment: { blob: :variant_records },
        profile_image_attachment: { blob: :variant_records },

        # Community association with its own attachments
        community: [
          :string_translations,
          :text_translations,
          { profile_image_attachment: { blob: :variant_records } },
          { cover_image_attachment: { blob: :variant_records } }
        ],

        # Content blocks
        platform_blocks: {
          block: %i[
            string_translations
            text_translations
          ]
        },

        # Person platform memberships with all necessary nested associations
        person_platform_memberships: [
          {
            member: [
              :string_translations,
              :text_translations,
              { profile_image_attachment: { blob: :variant_records } }
            ]
          },
          {
            role: %i[
              string_translations
              text_translations
            ]
          }
        ]
      )
    end

    def load_platform_connections
      @show_platform_connections = true
      @platform_connections = platform_connection_scope
      @platform_connection_status_counts = Hash.new(0).merge(@platform_connections.unscope(:order).group(:status).count)
    end

    def show_safety_review?
      policy(::BetterTogether::Safety::Case).index?
    end

    def load_safety_review_summary
      @show_safety_review = true
      report_scope = policy_scope(::BetterTogether::Report)

      @safety_review_snapshot = ::BetterTogether::Safety::LocalReviewSnapshotService.new(
        case_scope: policy_scope(::BetterTogether::Safety::Case),
        report_scope:
      ).call
      @safety_review_report_count = report_scope.count
    end

    def platform_connection_scope
      base_scope = policy_scope(::BetterTogether::PlatformConnection)

      base_scope.where(source_platform: @platform)
                .or(base_scope.where(target_platform: @platform))
                .includes(:source_platform, :target_platform)
                .order(updated_at: :desc)
    end
  end
end
