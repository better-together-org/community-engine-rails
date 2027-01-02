# frozen_string_literal: true

module BetterTogether
  module Api
    module Oauth
      # Controller for managing OAuth applications via the API
      # Allows users to register and manage applications that access the API
      class ApplicationsController < BetterTogether::ApplicationController
        # Use api_user scope — this controller lives under /api/ where devise_for :users
        # inside namespace :api creates the :api_user Devise/Warden scope.
        before_action :authenticate_api_user!
        before_action :set_application, only: %i[show update destroy]

        private

        def current_user
          current_api_user
        end

        public

        # GET /api/oauth_applications
        def index
          authorize BetterTogether::OauthApplication
          @applications = current_user.person.oauth_applications.order(created_at: :desc)

          respond_to do |format|
            format.json { render json: serialize_applications(@applications) }
          end
        end

        # GET /api/oauth_applications/:id
        def show
          return if performed?

          authorize @application
          respond_to do |format|
            format.json { render json: serialize_application(@application, include_secret: false) }
          end
        end

        # POST /api/oauth_applications
        def create
          @application = current_user.person.oauth_applications.build(application_params)
          authorize @application

          if @application.save
            respond_to do |format|
              format.json do
                # Include secret only on creation (it cannot be retrieved later)
                render json: serialize_application(@application, include_secret: true),
                       status: :created
              end
            end
          else
            respond_to do |format|
              format.json { render json: { errors: @application.errors }, status: :unprocessable_entity }
            end
          end
        end

        # PATCH/PUT /api/oauth_applications/:id
        def update
          return if performed?

          authorize @application
          if @application.update(application_params)
            respond_to do |format|
              format.json { render json: serialize_application(@application, include_secret: false) }
            end
          else
            respond_to do |format|
              format.json { render json: { errors: @application.errors }, status: :unprocessable_entity }
            end
          end
        end

        # DELETE /api/oauth_applications/:id
        def destroy
          return if performed?

          authorize @application
          @application.destroy!

          respond_to do |format|
            format.json { head :no_content }
          end
        end

        private

        def set_application
          @application = current_user.person.oauth_applications.find(params[:id])
        rescue ActiveRecord::RecordNotFound
          respond_to do |format|
            format.json do
              render json: { error: 'Application not found' }, status: :not_found
            end
          end
        end

        def application_params
          permitted = BetterTogether::OauthApplication.permitted_attributes
          # The same rule as the web screen: only platform managers decide who may sign in through an app.
          permitted += [:community_id, :post_logout_redirect_uris, { post_logout_redirect_uris: [] }] if platform_manager?
          attributes = params.require(:oauth_application).permit(*permitted)
          addresses = attributes[:post_logout_redirect_uris]
          attributes[:post_logout_redirect_uris] = addresses.join("\n") if addresses.is_a?(Array)
          attributes
        end

        def platform_manager?
          current_user.person.platform_manager?(::Current.platform)
        end

        def serialize_application(app, include_secret: false)
          data = {
            id: app.id,
            name: app.name,
            uid: app.uid,
            redirect_uri: app.redirect_uri,
            scopes: app.scopes.to_s,
            confidential: app.confidential,
            community_id: app.community_id,
            post_logout_redirect_uris: app.post_logout_redirect_uris,
            created_at: app.created_at
          }
          data[:secret] = app.plaintext_secret if include_secret
          { application: data }
        end

        def serialize_applications(apps)
          { applications: apps.map { |app| serialize_application(app)[:application] } }
        end
      end
    end
  end
end
