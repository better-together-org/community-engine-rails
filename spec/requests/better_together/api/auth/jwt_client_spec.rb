# frozen_string_literal: true

require 'rails_helper'

# What a browser client such as community-engine-vue relies on beyond sign-in itself.
RSpec.describe 'JWT sign-in for browser clients', :no_auth do
  let(:password) { 'SecureTest123!@#' }
  let(:user) { create(:better_together_user, :confirmed, password:) }

  def sign_in_token
    post '/api/auth/sign-in', params: { user: { email: user.email, password: } }, as: :json
    token = response.headers['Authorization']
    cookies.to_hash.each_key { |name| cookies.delete(name) } # only the token may authenticate what follows
    token
  end

  it 'stops accepting a token after an hour', :aggregate_failures do
    headers = { 'Authorization' => sign_in_token, 'Accept' => 'application/vnd.api+json' }

    travel 59.minutes
    get '/api/v1/people/me', headers: headers
    expect(response).to have_http_status(:ok)

    travel 2.minutes
    get '/api/v1/people/me', headers: headers
    expect(response).to have_http_status(:unauthorized)
  end

  describe 'from another origin' do
    let(:origin) { 'https://app.example.test' }
    let(:cors) do
      built = []
      app = ->(_env) { [200, {}, []] }
      middleware = Rails.application.config.middleware
      allow(middleware).to receive(:insert_before) { |_, klass, &block| built << klass.new(app, &block) }
      load BetterTogether::Engine.root.join('config/initializers/cors.rb')
      built.first
    end
    let(:cors_headers) do
      lambda do |from|
        env = Rack::MockRequest.env_for("#{BetterTogether.route_scope_path}/api/auth/sign-in",
                                        method: 'POST', 'HTTP_ORIGIN' => from)
        cors.call(env)[1].to_h.transform_keys(&:downcase)
      end
    end

    around do |example|
      was = ENV.fetch('ALLOWED_ORIGINS', nil)
      ENV['ALLOWED_ORIGINS'] = origin
      example.run
      ENV['ALLOWED_ORIGINS'] = was
    end

    it 'lets a listed origin read the token header' do
      expect(cors_headers.call(origin)).to include(
        'access-control-allow-origin' => origin, 'access-control-expose-headers' => 'Authorization'
      )
    end

    it 'allows no other origin' do
      expect(cors_headers.call('https://other.example.test')).not_to have_key('access-control-allow-origin')
    end
  end
end
