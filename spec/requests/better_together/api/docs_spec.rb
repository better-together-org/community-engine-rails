# frozen_string_literal: true

require 'rails_helper'

# Public API reference page and the OpenAPI document it loads.
# Criteria: docs/implementation/current_plans/api_contract_acceptance_criteria.md
RSpec.describe 'API documentation page', :no_auth do
  let(:docs_path) { '/api/docs' }
  let(:document_path) { '/api/docs/v1/swagger.yaml' }

  describe 'DOC-1 open without signing in' do
    it 'serves the page to a visitor' do
      get docs_path

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq('text/html')
      expect(response.body).to include('id="swagger-ui"')
    end

    it 'serves the page when the host platform is private' do
      BetterTogether::Platform.find_by(host: true).update!(privacy: 'private')

      get docs_path

      expect(response).to have_http_status(:ok)
    end

    it 'keeps the old index.html address working' do
      get '/api/docs/index.html'

      expect(response).to redirect_to('/api/docs')
    end

    it 'serves the vendored assets as scripts and styles', :aggregate_failures do
      { 'swagger-ui-bundle.js' => 'text/javascript', 'swagger-ui.css' => 'text/css',
        'docs.js' => 'text/javascript', 'docs.css' => 'text/css' }.each do |name, type|
        get "/api/docs/assets/#{name}"

        expect(response).to have_http_status(:ok), name
        expect(response.media_type).to eq(type), name
      end
    end

    it 'serves only the listed assets' do
      get '/api/docs/assets/secrets.js'

      expect(response).to have_http_status(:not_found)
    end

    it 'translates the page' do
      get docs_path, params: { locale: 'fr' }

      expect(Nokogiri::HTML(response.body).at_css('h1').text).to eq(I18n.t('better_together.api.docs.heading', locale: :fr))
      expect(response.body).to include('<html lang="fr"')
    end

    it 'ignores an unknown locale' do
      get docs_path, params: { locale: 'zz' }

      expect(response).to have_http_status(:ok)
    end
  end

  describe 'DOC-2 calls go to the platform serving the page' do
    it 'names the serving platform as the server, never a development host' do
      get document_path

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq('application/yaml')
      expect(YAML.safe_load(response.body)['servers']).to eq([{ 'url' => '/' }])
    end

    it 'includes the route scope in the server address' do
      allow(BetterTogether).to receive(:route_scope_path).and_return('bt')

      get document_path

      document = YAML.safe_load(response.body)
      expect(document['servers']).to eq([{ 'url' => '/bt' }])
      flow = document.dig('components', 'securitySchemes', 'oauth2', 'flows', 'authorizationCode')
      expect(flow).to include('authorizationUrl' => '/bt/api/oauth/authorize', 'tokenUrl' => '/bt/api/oauth/token')
    end
  end

  describe 'addresses a host app can produce' do
    it 'leaves the absolute OAuth addresses of a host document alone under a prefix' do
      url = 'https://auth.example.org/token'
      flows = { 'authorizationCode' => { 'tokenUrl' => url } }
      own = Pathname.new(Dir.mktmpdir).join('swagger.yaml')
      own.write({ 'components' => { 'securitySchemes' => { 'oauth2' => { 'flows' => flows } } } }.to_yaml)
      allow(BetterTogether::ApiContract).to receive(:document_path).and_return(own)

      get document_path, env: { 'SCRIPT_NAME' => '/community' }

      document = YAML.safe_load(response.body)
      expect(document.dig('components', 'securitySchemes', 'oauth2', 'flows', 'authorizationCode', 'tokenUrl')).to eq(url)
    end

    it 'does not offer a suffixed page whose assets would not resolve' do
      get '/api/docs.html'

      expect(response).not_to have_http_status(:ok)
    end

    it 'includes the mount prefix in the server address' do
      get document_path, env: { 'SCRIPT_NAME' => '/community' }

      expect(YAML.safe_load(response.body)['servers']).to eq([{ 'url' => '/community' }])
    end

    it 'ignores a malformed definition choice' do
      get docs_path, params: { definition: ['1'] }

      expect(response).to have_http_status(:ok)
    end
  end

  describe 'host application definitions' do
    before do
      allow(BetterTogether).to receive(:swagger_additional_endpoints)
        .and_return([['/host-api.yaml', 'Host API']])
    end

    it 'offers each definition and loads the chosen one', :aggregate_failures do
      get docs_path, params: { definition: '1' }

      expect(response.body).to include('Host API')
      expect(response.body).to include('data-document-url="/host-api.yaml"')
    end

    it 'falls back to the engine document for an unknown choice' do
      get docs_path, params: { definition: '99' }

      expect(response.body).to include("data-document-url=\"#{document_path}\"")
    end
  end

  describe 'OPS-1 works under the normal security policy' do
    it 'loads every script and style from the platform itself, with nothing inline', :aggregate_failures do
      get docs_path
      page = Nokogiri::HTML(response.body)

      expect(page.css('script').map { |tag| tag['src'] }).to all(start_with('/api/docs/assets/'))
      expect(page.css('link[rel="stylesheet"]').map { |tag| tag['href'] }).to all(start_with('/api/docs/assets/'))
      expect(page.css('script').map(&:text).join.strip).to be_empty
    end

    it 'is served by the engine itself, not by a gem loaded after boot' do
      get docs_path

      expect(controller).to be_a(BetterTogether::Api::DocsController)
    end
  end

  context 'with additions in the host application' do
    let(:host) { Pathname(Dir.mktmpdir('api-host', Rails.root.join('tmp').to_s)) }

    after { FileUtils.rm_rf(host) }

    it "HOST-1 serves the host's own document", :skip_api_contract do
      host.join('config/api_contract').mkpath
      host.join('swagger/v1').mkpath
      host.join('swagger/v1/swagger.yaml').write({ 'openapi' => '3.1.0', 'info' => { 'title' => 'Host API' } }.to_yaml)
      allow(BetterTogether::ApiContract).to receive(:host_root).and_return(host)

      get '/api/docs/v1/swagger.yaml', headers: { 'Accept' => 'application/yaml' }

      expect(YAML.safe_load(response.body).dig('info', 'title')).to eq('Host API')
    end

    it 'reads the document once until the file changes', :aggregate_failures, :skip_api_contract do
      host.join('config/api_contract').mkpath
      host.join('swagger/v1').mkpath
      file = host.join('swagger/v1/swagger.yaml')
      file.write({ 'openapi' => '3.1.0', 'info' => { 'title' => 'First' } }.to_yaml)
      allow(BetterTogether::ApiContract).to receive(:host_root).and_return(host)
      allow(YAML).to receive(:safe_load_file).and_call_original

      2.times { get '/api/docs/v1/swagger.yaml', headers: { 'Accept' => 'application/yaml' } }
      expect(YAML).to have_received(:safe_load_file).with(file).once

      file.write({ 'openapi' => '3.1.0', 'info' => { 'title' => 'Second' } }.to_yaml)
      later = file.mtime.to_i + 5
      File.utime(later, later, file)
      get '/api/docs/v1/swagger.yaml', headers: { 'Accept' => 'application/yaml' }
      expect(YAML.safe_load(response.body).dig('info', 'title')).to eq('Second')
    end
  end
end
