# frozen_string_literal: true

module BetterTogether
  module Api
    module Auth
      # JSONAPI resource for user sessions
      class SessionsController < BetterTogether::Users::SessionsController
        respond_to :json

        # Devise::SessionsController inherits from ApplicationController (with CSRF).
        # API JSON requests must use null_session strategy instead of raising an exception.
        protect_from_forgery with: :null_session, if: -> { request.format.json? }

        skip_before_action :check_platform_privacy, raise: false
        prepend_before_action :authenticate_api_user!, only: :destroy
        # Devise's own params sign-in can run before #create, so the code is checked ahead of everything.
        prepend_before_action :check_second_factor, only: :create
        skip_before_action :verify_signed_out_user, only: :destroy

        def create
          self.resource = find_resource

          return render_invalid_credentials unless valid_credentials?(resource)

          sign_in(resource_name, resource)
          respond_with(resource)
        end

        def destroy
          unless request.headers['Authorization'].present?
            return render json: { error: I18n.t('devise.failure.unauthenticated') }, status: :unauthorized
          end

          return render json: { error: I18n.t('devise.failure.unauthenticated') }, status: :unauthorized unless current_api_user

          # devise-jwt revokes the token at the Rack/Warden level via revocation_requests config.
          # We just need to sign out the api_user scope and respond.
          sign_out(:api_user)
          respond_to_on_destroy
        end

        protected

        def find_resource
          resource_class.find_for_authentication(email: params.dig(:user, :email))
        end

        def valid_credentials?(resource)
          password = params.dig(:user, :password)
          resource&.valid_password?(password) && resource.active_for_authentication?
        end

        # Asked only once the password is right, so the answer tells a stranger nothing.
        def check_second_factor
          resource = find_resource
          return unless resource&.second_factor? && valid_credentials?(resource)
          return request.env[SecondFactorGate::ENV_PASSED] = resource.id if second_factor_code_good?(resource)

          render json: { error: I18n.t('devise.failure.second_factor_required'), code: 'second_factor_required' },
                 status: :unauthorized
        end

        def second_factor_code_good?(resource)
          code = params.dig(:user, :otp_attempt).presence
          return false unless code && SecondFactorGate.attempt_allowed?(resource)
          return false unless resource.verify_second_factor!(code)

          SecondFactorGate.clear_attempts(resource)
          true
        end

        def render_invalid_credentials
          render json: { error: I18n.t('devise.failure.invalid', authentication_keys: 'email') },
                 status: :unauthorized
        end

        # Return JWT token and user info on successful authentication
        def respond_with(resource, _opts = {}) # rubocop:todo Metrics/AbcSize, Metrics/MethodLength
          token = request.env['warden-jwt_auth.token']

          render json: {
            data: {
              type: 'sessions',
              id: resource.id,
              attributes: {
                email: resource.email,
                token: token,
                confirmed: resource.confirmed_at.present?
              },
              relationships: {
                person: {
                  data: resource.person ? { type: 'people', id: resource.person.id } : nil
                }
              }
            },
            included: if resource.person
                        [
                          {
                            type: 'people',
                            id: resource.person.id,
                            attributes: {
                              name: resource.person.name,
                              identifier: resource.person.identifier,
                              privacy: resource.person.privacy,
                              locale: resource.person.locale,
                              time_zone: resource.person.time_zone
                            }
                          }
                        ]
                      else
                        []
                      end
          }
        end

        def respond_to_on_destroy
          render json: {
            message: 'Logged out successfully'
          }, status: :ok
        end

        def after_sign_in_path_for(_resource); end
      end
    end
  end
end
