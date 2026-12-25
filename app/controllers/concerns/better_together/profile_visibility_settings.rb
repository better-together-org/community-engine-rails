# frozen_string_literal: true

module BetterTogether
  # The privacy tab of settings: members choose who can see their profile.
  module ProfileVisibilitySettings
    extend ActiveSupport::Concern

    # A reload or language switch after a failed save arrives here by GET.
    def show_profile_visibility
      redirect_to settings_path(locale: I18n.locale, anchor: 'privacy')
    end

    def update_profile_visibility
      result = change_profile_visibility

      if result.success?
        redirect_to settings_path(locale: I18n.locale, anchor: 'privacy'), status: :see_other,
                                                                           notice: visibility_saved_notice
      elsif %i[unavailable not_allowed].include?(result.error)
        head :forbidden
      else
        render_profile_visibility_error(result.error)
      end
    end

    def update_profile_identity
      result = change_profile_identity

      if result.success?
        redirect_to settings_path(locale: I18n.locale, anchor: 'privacy'), status: :see_other,
                                                                           notice: identity_saved_notice
      elsif %i[unavailable not_allowed].include?(result.error)
        head :forbidden
      else
        @person.reload
        @profile_identity_error = result.error
        @profile_identity_choice = params.permit(:identity_disclosure, :anonymous_credits).to_h
        load_developer_tab_data
        render 'better_together/settings/index', status: :unprocessable_entity
      end
    end

    private

    def change_profile_identity
      BetterTogether::ProfileVisibility::IdentityChange.call(
        person: @person, actor: @person, disclosure: params[:identity_disclosure],
        anonymous_credits: params[:anonymous_credits], accept_agreement: params[:accept_identity_agreement],
        context: { request:, flow: 'settings' }
      )
    end

    def change_profile_visibility
      BetterTogether::ProfileVisibility::Change.call(
        person: @person, privacy: params[:privacy], actor: @person,
        accept_agreement: params[:accept_agreement], context: { request:, flow: 'settings' }
      )
    end

    def identity_saved_notice
      t('better_together.settings.profile_identity.saved')
    end

    def visibility_saved_notice
      t("better_together.settings.profile_visibility.saved.#{BetterTogether::ProfileVisibility.wording_for(@person.privacy)}")
    end

    def render_profile_visibility_error(error)
      @person.reload
      @profile_visibility_error = error
      @profile_visibility_choice = params[:privacy]
      load_developer_tab_data
      render 'better_together/settings/index', status: :unprocessable_entity
    end
  end
end
