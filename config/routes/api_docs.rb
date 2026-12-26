# frozen_string_literal: true

# Public API reference. Served by the engine so it works in every host app.
get 'docs', to: 'docs#show', as: :docs, defaults: { format: :html }, format: false
get 'docs/index', to: redirect { |_params, request| request.path.sub(%r{/index(\.html)?\z}, '') }
get 'docs/mcp', to: 'docs#mcp', as: :docs_mcp, defaults: { format: :html }, format: false
get 'docs/v1/swagger.yaml', to: 'docs#openapi', as: :docs_openapi, format: false
get 'docs/assets/:name', to: 'docs#asset', as: :docs_asset, format: false, constraints: { name: %r{[^/]+} }
