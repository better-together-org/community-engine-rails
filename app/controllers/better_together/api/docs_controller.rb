# frozen_string_literal: true

require 'better_together/api_contract'

module BetterTogether
  module Api
    # Public API reference: the page, the OpenAPI document and the Swagger UI assets. It needs no sign-in, platform
    # record or host layout, so it renders the same on every platform.
    class DocsController < ActionController::Base # rubocop:disable Rails/ApplicationController
      ASSET_TYPES = {
        'swagger-ui-bundle.js' => 'text/javascript',
        'swagger-ui.css' => 'text/css',
        'docs.js' => 'text/javascript',
        'oauth2-redirect.html' => 'text/html',
        'oauth2-redirect.js' => 'text/javascript',
        'docs.css' => 'text/css'
      }.freeze

      # Rendered documents by file, modification time and mount point. Per process, so a deploy starts empty.
      RENDERED_DOCUMENTS = Concurrent::Map.new

      layout false

      protect_from_forgery with: :exception

      # Rails refuses to answer a plain GET with JavaScript; these are static files with nothing per-user in them.
      skip_after_action :verify_same_origin_request, only: :asset

      around_action :use_requested_locale, only: %i[show mcp]

      def show
        @definitions = definitions
        choice = params[:definition].to_s.to_i
        @selected = choice.between?(0, @definitions.size - 1) ? choice : 0
      end

      # The MCP tools, read from the running application.
      def mcp
        return head :not_found unless Rails.application.config.mcp.enabled

        @docs_path = request.path.chomp('/').delete_suffix('/mcp')
        @tools = McpToolCatalog.new.tools
      end

      # The committed document (the host's own, when it has additions) with the server set to the platform that is serving it.
      def openapi
        path = document_path
        body = RENDERED_DOCUMENTS.compute_if_absent([path.to_s, path.mtime, server_url]) { render_document(path) }
        render plain: body, content_type: 'application/yaml'
      end

      def asset
        type = ASSET_TYPES[params[:name]]
        return head :not_found unless type

        expires_in 1.hour, public: true
        send_file BetterTogether::Engine.root.join('lib/better_together/api_docs/assets', params[:name]),
                  type:, disposition: :inline
      end

      private

      def render_document(path)
        document = YAML.safe_load_file(path)
        document['servers'] = [{ 'url' => server_url }]
        prefix_oauth_urls(document)
        document.to_yaml
      end

      def document_path
        own = BetterTogether::ApiContract.document_path
        own.file? ? own : BetterTogether::ApiContract.root.join(BetterTogether::ApiContract::DOCUMENT_PATH)
      end

      def definitions
        own = ["#{request.path.chomp('/')}/v1/swagger.yaml", t('better_together.api.docs.default_definition')]
        [own, *BetterTogether.swagger_additional_endpoints]
      end

      def server_url
        # script_name is the prefix the host app mounts the engine under.
        [request.script_name.chomp('/'), BetterTogether.route_scope_path.to_s.delete_prefix('/')].join('/').chomp('/').presence || '/'
      end

      # Swagger UI resolves a root-relative OAuth URL against the host, not against `servers`.
      def prefix_oauth_urls(document)
        prefix = server_url.chomp('/')
        flows = document.dig('components', 'securitySchemes', 'oauth2', 'flows').to_h
        flows.each_value do |flow|
          %w[authorizationUrl tokenUrl].each do |key|
            flow[key] = "#{prefix}#{flow[key]}" if flow[key].to_s.match?(%r{\A/(?!/)})
          end
        end
      end

      def use_requested_locale(&)
        requested = params[:locale].to_s
        locale = I18n.available_locales.map(&:to_s).include?(requested) ? requested : I18n.default_locale
        I18n.with_locale(locale, &)
      end
    end
  end
end
