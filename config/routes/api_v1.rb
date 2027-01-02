# frozen_string_literal: true

# API v1 resource routes

namespace :v1 do # rubocop:disable Metrics/BlockLength
  # People
  get 'people/me', to: 'people#me'
  get 'me/data_exports', to: 'person_data_exports#index'
  post 'me/data_exports', to: 'person_data_exports#create'
  get 'me/data_exports/:id', to: 'person_data_exports#show'
  get 'me/deletion_requests', to: 'person_deletion_requests#index'
  post 'me/deletion_requests', to: 'person_deletion_requests#create'
  delete 'me/deletion_requests/:id', to: 'person_deletion_requests#destroy'
  jsonapi_resources :people
  # NOTE: Relationship routes omitted until all related resources exist

  # Short Links
  jsonapi_resources :short_links

  # Communities
  jsonapi_resources :communities
  # NOTE: Relationship routes omitted until all related resources exist

  # Roles (read-only)
  jsonapi_resources :roles, only: %i[index show]

  # Events
  jsonapi_resources :events

  # Posts
  jsonapi_resources :posts

  # Categories (read and write for category editors)
  jsonapi_resources :categories, only: %i[index show create update]

  # Replies
  jsonapi_resources :comments, only: %i[index show create update destroy]

  # A person's own follows and mutes
  jsonapi_resources :follows, only: %i[index show]
  post 'follows', to: 'follows#create'

  # Read marks (a person's own)
  jsonapi_resources :post_read_states, only: %i[index show]
  post 'post_read_states', to: 'post_read_states#create'

  # Support requests, their threads and history
  get 'support_requests', to: 'support_requests#index'
  post 'support_requests', to: 'support_requests#create'
  get 'support_requests/:id', to: 'support_requests#show'
  get 'support_requests/:support_request_id/messages', to: 'support_messages#index'
  post 'support_requests/:support_request_id/messages', to: 'support_messages#create'
  get 'support_requests/:support_request_id/events', to: 'support_messages#events'

  # Conversations
  jsonapi_resources :conversations, only: %i[index show create update]

  # Messages (create-only for sending, index/show for reading)
  jsonapi_resources :messages, only: %i[index show create]

  # Notifications (read + mark as read)
  jsonapi_resources :notifications, only: %i[index show update]
  post 'notifications/mark_all_read', to: 'notifications#mark_all_read'

  # Person Community Memberships
  jsonapi_resources :person_community_memberships, only: %i[index show create update]

  # Person Blocks
  jsonapi_resources :person_blocks, only: %i[index show create destroy]

  # Invitations
  jsonapi_resources :invitations, only: %i[index show create update]

  # Broadcasts: read through JSON:API, writes and sending through the shared services
  jsonapi_resources :broadcasts, only: %i[index show]
  post 'broadcasts', to: 'broadcasts#create'
  patch 'broadcasts/:id', to: 'broadcasts#update'
  post 'broadcasts/:id/send', to: 'broadcasts#deliver'
  post 'broadcasts/:id/schedule', to: 'broadcasts#schedule'
  post 'broadcasts/:id/cancel', to: 'broadcasts#cancel'

  # Metrics (custom summary endpoint, read-only)
  get 'metrics/summary', to: 'metrics_summary#show'

  # Quotas (read-only - usage/limit numbers an external poller or dashboard reads)
  jsonapi_resources :quotas, only: %i[index show]
  jsonapi_resources :quota_usages, only: %i[index show]
  jsonapi_resources :quota_balances, only: %i[index show]

  # Pages and Content Blocks
  jsonapi_resources :pages
  jsonapi_resources :authorships
  jsonapi_resources :page_blocks

  # Content Blocks (all STI types — filter by page_id or type)
  jsonapi_resources :blocks

  # Navigation
  jsonapi_resources :navigation_areas, only: %i[index show create update]
  jsonapi_resources :navigation_items
  jsonapi_resources :robots, only: %i[index show create update]

  # Geography (read-only)
  jsonapi_resources :geography_continents, only: %i[index show]
  jsonapi_resources :geography_countries, only: %i[index show]
  jsonapi_resources :geography_states, only: %i[index show]
  jsonapi_resources :geography_regions, only: %i[index show]
  jsonapi_resources :geography_settlements, only: %i[index show]

  # Uploads
  jsonapi_resources :uploads

  # Joatu Exchange
  jsonapi_resources :joatu_offers
  jsonapi_resources :joatu_requests
  jsonapi_resources :joatu_agreements, only: %i[index show create update]
  post 'joatu_agreements/:id/accept', to: 'joatu_agreements#accept'
  post 'joatu_agreements/:id/cancel', to: 'joatu_agreements#cancel'
  post 'joatu_agreements/:id/reject', to: 'joatu_agreements#reject'

  # Membership requests — create is public (unauthenticated); read/manage require auth
  jsonapi_resources :membership_requests, only: %i[index show create destroy]

  # Webhook management (outbound subscriptions)
  jsonapi_resources :webhook_endpoints
  post 'webhook_endpoints/:id/test', to: 'webhook_endpoints#test'

  # Inbound webhooks (receive events from external systems)
  post 'webhooks/receive', to: 'webhooks#receive'

  # Host app extension point — add app-specific JSONAPI resources to this namespace.
  # Configure in host app (e.g. config/initializers/better_together.rb):
  #   BetterTogether.api_v1_routes_extension = proc do
  #     jsonapi_resources :wayfinders
  #     jsonapi_resources :venues
  #   end
  instance_exec(&BetterTogether.api_v1_routes_extension) if BetterTogether.api_v1_routes_extension
end
