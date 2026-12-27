# frozen_string_literal: true

require 'sidekiq/web'
require 'rswag/ui'
require 'rswag/api'

BetterTogether::Engine.routes.draw do # rubocop:todo Metrics/BlockLength
  concern :membership_lifecycle do
    member do
      patch :end_membership
      patch :suspend
      patch :reinstate
    end
  end

  # Short link public redirect — no locale prefix keeps URLs short
  get '/s/:code', to: 'short_link_redirects#show', as: :short_link_redirect

  # Stable locale-free file paths: /f/:id views the file, /f/:id/download forces a download
  get '/f/:id', to: 'uploads#inline', as: :short_file
  get '/f/:id/download', to: 'uploads#download', as: :short_file_download

  # Sitemap index (no locale)
  get '/sitemap.xml.gz', to: 'sitemaps#index', as: :sitemap_index

  # Per-platform robots.txt (no locale). Host apps must remove their static
  # public/robots.txt for this dynamic route to take effect.
  get '/robots.txt', to: 'robots_txt#show', as: :robots_txt, defaults: { format: 'text' }
  post '/inbound-email/relay', to: 'inbound_emails#create', as: :inbound_email_relay
  get '/bot-defense/challenges/:form_id',
      to: 'bot_defense/challenges#show',
      as: :bot_defense_challenge,
      defaults: { format: :json }

  get '/content-security/active-storage/blobs/proxy/:signed_id/*filename',
      to: 'content_security/active_storage/blobs/proxy#show',
      as: :content_security_service_blob_proxy
  get '/content-security/active-storage/representations/proxy/:signed_blob_id/:variation_key/*filename',
      to: 'content_security/active_storage/representations/proxy#show',
      as: :content_security_blob_representation_proxy

  # Enable Omniauth for Devise
  devise_for :users, class_name: BetterTogether.user_class.to_s,
                     only: :omniauth_callbacks,
                     controllers: { omniauth_callbacks: 'better_together/users/omniauth_callbacks' }

  # Explicit route for OAuth failure callback
  get 'users/auth/failure', to: 'users/omniauth_callbacks#failure', as: :oauth_failure

  scope ':locale', # rubocop:todo Metrics/BlockLength
        locale: /#{I18n.available_locales.join('|')}/ do
    # Locale-specific sitemap
    get '/sitemap.xml.gz', to: 'sitemaps#show', as: :sitemap

    # bt base path
    scope path: BetterTogether.route_scope_path do # rubocop:todo Metrics/BlockLength
      # Aug 2nd 2024: Inherit from blank devise controllers to fix issue generating locale paths for devise
      # https://github.com/heartcombo/devise/issues/4282#issuecomment-259706108
      # Uncomment unlocks if/when used
      devise_for :users,
                 class_name: BetterTogether.user_class.to_s,
                 controllers: {
                   confirmations: 'better_together/users/confirmations',
                   passwords: 'better_together/users/passwords',
                   registrations: 'better_together/users/registrations',
                   sessions: 'better_together/users/sessions'
                   #  unlocks: 'better_together/users/unlocks'
                 },
                 module: 'devise',
                 skip: %i[unlocks omniauth_callbacks],
                 path: 'users',
                 path_names: {
                   sign_in: 'sign-in',
                   sign_out: 'sign-out',
                   sign_up: 'sign-up'
                 },
                 defaults: { format: :html, locale: I18n.locale }

      get 'search', to: 'search#search'

      # Signed unsubscribe links from notice emails work without signing in.
      get 'notices/unsubscribe/:token', to: 'notice_unsubscribes#show', as: :notice_unsubscribe
      post 'notices/unsubscribe/:token', to: 'notice_unsubscribes#create'

      # Public community viewing - must be BEFORE authenticated routes
      resources :communities, only: %i[index]
      resources :communities, only: %i[show], path: 'c', as: 'community' do
        resources :membership_requests,
                  controller: 'membership_requests',
                  only: %i[index show new create destroy] do
          member do
            post :approve
            post :decline
          end
        end
      end

      # Public person profile viewing - must be BEFORE authenticated routes
      resources :people, only: %i[show], path: 'p', as: 'person'

      devise_scope :user do
        unauthenticated :user do
          # Avoid clobbering admin users_path helper; keep redirect but rename helper
          get 'users', to: redirect('users/sign-in'), as: :redirect_users # redirect for user after_sign_up
        end
        authenticated :user do
          get 'users', to: redirect('settings#account'), as: :settings_account
        end
      end

      # Agreement status page - authentication enforced by controller's before_action
      # Must come BEFORE the public resources :agreements route to avoid conflicts
      get 'agreements/status', to: 'agreements_status#index', as: :agreements_status
      post 'agreements/status', to: 'agreements_status#create'

      # Calendar feed route - accessible without authentication (token-based auth in controller)
      get 'calendars/:id/feed', to: 'calendars#feed', as: :feed_calendar

      # Short link generation for public content — guests can generate share links
      post 'short_links/ensure', to: 'short_links#ensure', as: :ensure_content_short_link

      post 'view_preferences', to: 'view_preferences#update', as: :view_preferences

      # Exchange hub and public browsing — must be BEFORE authenticated routes
      # Hub serves as a public landing page; write/member actions are gated below.
      #
      # The two explicit `new` routes just below are declared here, ahead of the
      # `show` resources, so they win the literal path segment `/exchange/requests/new`
      # (and `/offers/new`). The authenticated block further down also declares
      # `resources ... except: %i[index show]` (which includes its own `new` with the
      # same name/path — harmless duplication, see note there) — Rails tries routes in
      # declaration order, so without these earlier entries the literal "new" segment
      # would match the `show` route first (with id == "new", since Offers/Requests
      # use FriendlySlug and `:id` is normally a slug string, not a format-restricted
      # UUID — a plain id constraint can't safely exclude just "new" without an
      # unreliable regex lookahead). Declared with an explicit controller/path (not
      # nested in `namespace :joatu`) so `as:` isn't double-prefixed with "joatu_".
      # Access control for these actions is still fully enforced by
      # OfferPolicy#new?/RequestPolicy#new? in the controller regardless of route order.
      get 'exchange/offers/new',   to: 'joatu/offers#new',   as: :new_joatu_offer
      get 'exchange/requests/new', to: 'joatu/requests#new', as: :new_joatu_request

      namespace :joatu, path: 'exchange' do
        get '/', to: 'hub#index', as: :hub
        resources :offers,   only: %i[index show]
        resources :requests, only: %i[index show]
      end

      namespace :geography, path: :g do
        resources :settlements, only: %i[index show] do
          get :weather, on: :member
        end

        authenticated :user, ->(u) { u.host_platform_manager? } do
          resources :settlements, except: %i[index show]
        end
      end

      # These routes are only exposed for logged-in users
      get 'support', to: 'support#show', as: :support
      scope 'support/contact', controller: 'support_public_requests' do
        get '/', action: :new, as: :new_support_contact
        post '/', action: :create, as: :support_contact
        get 'sent', action: :sent, as: :support_contact_sent
      end
      scope 'support/guest', controller: 'support_guest_requests' do
        get '/', action: :show, as: :support_guest_request
        post 'confirm', action: :confirm, as: :confirm_support_guest_request
        post 'messages', action: :reply, as: :reply_support_guest_request
        post 'close', action: :close, as: :close_support_guest_request
        get 'messages/:message_id/files/:file_id', action: :file, as: :file_support_guest_request
      end
      scope 'support/queue', controller: 'support_queue' do
        get '/', action: :index, as: :support_queue
        get 'operator', action: :operator, as: :operator_support_queue
        get ':id/escalate', controller: 'support_escalations', action: :new, as: :new_escalate_support_queue_item
        post ':id/escalate', controller: 'support_escalations', action: :create, as: :escalate_support_queue_item
        get ':id', action: :show, as: :support_queue_item
        post ':id/claim', action: :claim, as: :claim_support_queue_item
        patch ':id', action: :update, as: :update_support_queue_item
      end
      # Outside the signed-in block so an email link leads to sign-in, not a missing page.
      resources :support_requests, path: 'support/requests', only: %i[index show new create] do
        member do
          post :close
          post :reopen
        end
        resources :messages, only: :create, controller: 'support_messages' do
          get 'files/:file_id', action: :download, on: :member, as: :file
        end
      end

      authenticated :user do # rubocop:todo Metrics/BlockLength
        resources :short_links

        resources :agreements do
          member do
            post :accept
          end
        end

        resources :calendars
        resources :calls_for_interest, except: %i[index show]
        resources :communities, only: %i[create new]
        resources :communities, only: %i[edit update destroy], path: 'c' do
          resources :invitations, only: %i[create destroy] do
            collection do
              get :available_people
            end
            member do
              put :resend
            end
          end

          resources :person_community_memberships, only: %i[create destroy], concerns: :membership_lifecycle do
            delete :leave, on: :member
          end

          # Community-scoped integrations (accessible to community admins)
          resources :webhook_endpoints,
                    controller: 'community_webhook_endpoints',
                    as: :community_webhook_endpoints do
            member do
              post :test
            end
          end
        end

        resources :conversations, only: %i[index new create update show] do
          resources :messages, only: %i[index new create]
          member do
            put :leave_conversation
          end
        end

        resources :message_requests, only: %i[index show create] do
          member do
            put :accept
            put :decline
          end
        end

        get 'locations/available', to: 'locations#available', as: :available_locations
        get 'locations/geography', to: 'locations#geography', as: :geography_locations

        resources :events, except: %i[index show] do
          collection do
            get :available_hosts
            get :recurrence_preview
          end
          resources :invitations, only: %i[create destroy] do
            collection do
              get :available_people
            end
            member do
              put :resend
            end
          end
        end

        namespace :geography do
          resources :maps, only: %i[show update create index] # these are needed by the polymorphic url helper
        end

        # Help banner preferences
        post 'help_banners/hide', to: 'help_preferences#hide', as: :hide_help_banner
        post 'help_banners/show', to: 'help_preferences#show', as: :show_help_banner

        scope path: 'hub' do
          get '/', to: 'hub#index', as: :hub
          get 'activities', to: 'hub#activities', as: :hub_activities
          get 'recent_offers', to: 'hub#recent_offers', as: :hub_recent_offers
          get 'recent_requests', to: 'hub#recent_requests', as: :hub_recent_requests
          get 'suggested_matches', to: 'hub#suggested_matches', as: :hub_suggested_matches
        end

        scope path: 'federation-hub' do
          get '/', to: 'federation_hub#index', as: :federation_hub
          get 'activity', to: 'federation_hub#activity', as: :federation_hub_activity
        end

        resources :notifications, only: %i[index] do
          member do
            post :mark_as_read
          end

          collection do
            get :dropdown
            post :mark_all_as_read, to: 'notifications#mark_as_read'
            post :mark_record_as_read, to: 'notifications#mark_as_read'
          end
        end

        resources :person_blocks, path: :blocks, only: %i[index new create destroy] do
          collection do
            get :search
          end
        end

        resources :broadcasts, only: %i[index show new create edit update] do
          member do
            post :deliver
            post :schedule
            post :cancel
            post :test_send
          end
        end

        resources :reports, only: %i[index show new create] do
          resource :followup, only: :create, controller: 'report_followups'
        end

        resources :platform_connections, only: %i[index show new create edit update] do
          member do
            patch :approve
            patch :suspend
            patch :rotate_secret
          end
        end

        namespace :joatu, path: 'exchange' do
          # index + show are declared outside authenticated block for public access.
          # The `new` action for offers/requests is ALSO pre-declared, unauthenticated,
          # near the top of routes.rb (see comment there) so it wins the literal path
          # segment over the `show` route, which is tried first in table order — the
          # `new` routes generated here are unreachable duplicates kept only so
          # `resources` continues to read naturally; harmless (same controller/action).
          resources :offers, except: %i[index show] do
            member do
              get :respond_with_request
            end
          end
          resources :requests, except: %i[index show] do
            member do
              get :matches
              get :respond_with_offer
            end
          end
          resources :agreements do
            member do
              post :accept
              post :reject
              post :fulfill
              post :cancel
            end
          end

          # Platform-manager Joatu category management (policy-gated)
          resources :categories

          resources :response_links, only: [:create]
        end

        resources :maps, module: :geography

        scope path: :p do
          get 'me', to: 'people#show', as: 'my_profile', defaults: { id: 'me' }
        end

        resources :checklists, except: %i[index show] do
          member do
            get :completion_status
          end
          resources :checklist_items, only: %i[edit create update destroy] do
            member do
              patch :position
            end

            collection do
              patch :reorder
            end
            # endpoints for person-specific completion records (JSON)
            member do
              get 'person_checklist_item', to: 'person_checklist_items#show'
              post 'person_checklist_item', to: 'person_checklist_items#create', as: 'create_person_checklist_item'
            end
          end
        end

        resources :people, only: %i[update edit], path: :p do
          get 'me', to: 'people#show', as: 'my_profile'
          get 'me/edit', to: 'people#edit', as: 'edit_my_profile'
        end

        resources :person_access_grants, path: 'access-grants', only: %i[index show update] do
          member do
            post :revoke
          end
        end
        resources :person_links, path: 'person-links', only: %i[index show] do
          member do
            post :revoke
          end
        end
        resources :person_linked_seeds, path: 'linked-seeds', only: %i[index show]

        resources :person_platform_integrations

        resources :posts do
          member do
            post :read, to: 'post_read_states#create'
            %w[lock unlock pin unpin].each do |change|
              patch change, to: "post_moderation##{change}"
            end
          end
        end

        resources :comments, only: %i[create edit update destroy] do
          member do
            patch :hide
            patch :restore
          end
        end
        resources :follows, only: :create
        # Pages: open to any authenticated user at the routing layer, same as
        # events/posts/communities above — PagePolicy already does the
        # fine-grained per-action authorization (platform/community content
        # manager, or creator/editable_contributor for their own pages, or
        # self-service community member + accepted publishing agreement for
        # create?). Previously nested under the platform-manager-only host
        # dashboard scope, which blocked self-service creators from ever
        # reaching new/create, and would have also blocked them from viewing
        # or editing a page they'd created.
        resources :pages do
          scope module: 'content' do
            resources :page_blocks, only: %i[new destroy], defaults: { format: :turbo_stream }
          end
        end

        # `new` is disabled until platform provisioning is settled (see PlatformsController#new).
        resources :platforms, only: %i[index show create edit update] do
          member do
            get :theme_dark
            post :seed_export
            get :seed_download
          end
          resources :platform_invitations, only: %i[index create destroy] do
            member do
              put :resend
            end
          end
        end

        resources :person_seeds, only: %i[index show destroy], path: 'my/seeds' do
          collection { post :export }
        end

        get 'settings', to: 'settings#index'
        resources :person_data_exports, only: %i[create show]
        resources :person_deletion_requests, only: %i[create destroy]
        resources :platform_deletion_requests, only: %i[new create destroy]
        patch 'settings/preferences', to: 'settings#update_preferences', as: :update_settings_preferences
        patch 'settings/cookie_consent', to: 'cookie_consents#update', as: :settings_cookie_consent
        get 'settings/my_data', to: 'settings#my_data', as: :settings_my_data
        get 'settings/usage', to: 'settings#usage', as: :settings_usage
        post 'settings/mark_integration_notifications_read', to: 'settings#mark_integration_notifications_read',
                                                             as: :mark_integration_notifications_read

        # Personal OAuth application management (accessible to all authenticated users)
        scope path: 'settings' do
          resources :oauth_applications,
                    controller: 'oauth_applications',
                    as: :personal_oauth_applications,
                    path: 'applications'
        end

        # Only logged-in users have access to the AI translation feature for now. Needs code adjustments, too.
        scope path: :translations do
          post 'translate', to: 'translations#translate', as: :ai_translate
        end

        # Routes accessible to Platform Managers OR Analytics Viewers
        # rubocop:disable-next Metrics/BlockLength
        authenticated :user, lambda { |u|
          u.permitted_to?('view_metrics_dashboard') || u.platform_manager?
        } do
          scope path: 'host' do
            # Reporting for collected metrics
            namespace :metrics do
              resources :link_click_reports, only: %i[index new create] do
                member do
                  get :download
                end
              end

              resources :link_checker_reports, only: %i[index new create] do
                member do
                  get :download
                end
              end

              resources :page_view_reports, only: %i[index new create] do
                member do
                  get :download
                end
              end

              resources :user_account_reports, only: %i[index new create destroy] do
                member do
                  get :download
                end
              end

              resources :reports, only: [:index] do
                collection do
                  get :page_views_by_url_data
                  get :page_views_daily_data
                  get :link_clicks_by_url_data
                  get :link_clicks_daily_data
                  get :downloads_by_file_data
                  get :shares_by_platform_data
                  get :shares_by_url_and_platform_data
                  get :links_by_host_data
                  get :invalid_by_host_data
                  get :failures_daily_data
                  get :search_queries_by_term_data
                  get :search_queries_daily_data
                  get :search_health_data
                  get :search_health_panel
                  get :user_accounts_daily_data
                  get :user_confirmation_rate_data
                  get :user_registration_sources_data
                  get :user_cumulative_growth_data
                end
              end
            end
          end
        end

        # Background jobs: summary panel and the framed Sidekiq UI (manage_platform_jobs on the host platform).
        constraints BetterTogether::HostJobsConstraint.new do
          scope path: 'host/jobs' do
            get '/', to: 'host_jobs#show', as: 'host_jobs'
            get 'sidekiq', to: 'host_jobs#sidekiq', as: 'host_jobs_sidekiq'
            get 'summary', to: 'host_jobs#summary', as: 'host_jobs_summary'
          end
        end

        # Only logged-in Platform Managers have access to these routes
        # Custom code is gated by its own permission, which the platform stewards do not hold.
        code_manager = ->(u) { Current.platform.present? && u.permitted_to?('manage_platform_code', Current.platform) }
        authenticated :user, code_manager do
          scope path: 'host' do
            resources :platforms, only: [] do
              resources :platform_snippets, except: %i[show] do
                member { patch :move }
                collection { patch :toggle_all }
              end
            end
          end
        end

        # Host dashboard Weather tab. WeatherPolicy (manage_platform_settings on the host platform) is the gate.
        authenticated :user do
          scope path: 'host/weather', controller: 'weather_management' do
            get '/', action: :show, as: 'host_dashboard_weather'
            get 'switch/confirm', action: :confirm_feature, as: 'confirm_host_dashboard_weather_feature'
            patch 'switch', action: :update_feature, as: 'host_dashboard_weather_feature'
            get 'sources/:id', action: :source, as: 'host_dashboard_weather_source'
            get 'sources/:id/confirm', action: :confirm_source, as: 'confirm_host_dashboard_weather_source'
            patch 'sources/:id', action: :update_source
            get 'locations/:id/confirm', action: :confirm_location, as: 'confirm_host_dashboard_weather_location'
            patch 'locations/:id', action: :update_location, as: 'host_dashboard_weather_location'
          end
        end

        authenticated :user, ->(u) { u.platform_manager? } do # rubocop:todo Metrics/BlockLength
          scope path: 'host' do # rubocop:todo Metrics/BlockLength
            get '/', to: 'host_dashboard#index', as: 'host_dashboard'
            get 'membership-review', to: 'host_dashboard#membership_review', as: 'host_dashboard_membership_review'
            get 'safety-review', to: 'host_dashboard#safety_review', as: 'host_dashboard_safety_review'
            get 'federation-review',
                to: 'host_dashboard#platform_connection_review',
                as: 'host_dashboard_platform_connection_review'

            resources :categories

            # Lists all used content blocks. Allows setting built-in system blocks.
            namespace :content do
              resources :blocks do
                collection do
                  get :resource_search
                end
              end
            end

            # management for built-in Nav Areas and adding new ones for page sidebars.
            resources :navigation_areas do
              resources :navigation_items
            end

            # Role-based access control management
            resources :resource_permissions
            resources :roles

            # Pages moved to the generic authenticated scope above — see the
            # comment there. PagePolicy governs access; this host dashboard
            # section stays platform-manager-only for everything else.

            # Seed data management
            resources :seeds do
              # Seed catalog — on-demand planting of curated reference data (Geography today).
              # Must be `collection` routes (not a sibling scope) so Rails resolves them before
              # this resource's own GET/:id (show) route — a sibling `scope path: 'seeds'` block
              # placed after `resources :seeds` loses to `seeds#show` matching "catalog" as :id.
              collection do
                get 'catalog', to: 'seed_catalog#index', as: 'seed_catalog'
                post 'catalog/:catalog_key/plant/:category_key', to: 'seed_catalog#plant', as: 'seed_catalog_plant'
                post 'catalog/:catalog_key/plant_all', to: 'seed_catalog#plant_all', as: 'seed_catalog_plant_all'
              end
            end

            # People and memberships
            resources :people
            resources :person_community_memberships
            namespace :safety, path: 'safety' do
              resources :cases, only: %i[index show update], as: :cases do
                resources :actions, only: [:create]
                resources :notes, only: [:create]
                resources :agreements, only: %i[create update]
              end
            end

            # Platform list
            resources :platforms, only: %i[index show create edit update] do
              member do
                get :available_people
              end
              resources :feature_access_grants, except: :show
              resources :quota_grants, except: :show
              resources :robots, only: %i[index new create edit update destroy]
              resources :person_platform_memberships, concerns: :membership_lifecycle
              resources :platform_invitations, only: %i[create destroy] do
                put :resend, on: :member
              end
              resources :storage_configurations, except: %i[show] do
                member do
                  put :activate
                  post :test_connection
                end
              end
              resources :platform_domains, except: %i[show]
              resources :redirects, except: %i[show] do
                collection do
                  get :import, action: :new_import
                  post :import, action: :create_import
                end
              end
              resources :platform_identity_providers, except: %i[show], path: 'identity_providers'
              resources :platform_trusted_domains, except: %i[show], path: 'trusted_domains'
            end

            resources :users

            # Webhook and OAuth application management
            resources :webhook_endpoints do
              member do
                post :test
              end
            end
            resources :oauth_applications

            # Geography Routes for WIP Geography Feature
            namespace :geography do
              resources :continents, except: %i[new create destroy]
              resources :countries
              resources :regions
              resources :region_settlements
              resources :states
            end
          end
        end
      end

      # These routes all are accessible to unauthenticated users
      namespace :federation do
        post 'oauth/token', to: 'oauth_tokens#create', as: :oauth_token
        resource :content_feed, only: :show, controller: :content_feed
        resources :linked_seeds, only: :index, controller: :linked_seeds

        # Host app / extension gem hook — see BetterTogether.federation_routes_extension.
        instance_exec(&BetterTogether.federation_routes_extension) if BetterTogether.federation_routes_extension
      end

      resources :agreements, only: :show
      resources :calls_for_interest, only: %i[index show]
      # Public access: allow viewing public checklists
      resources :checklists, only: %i[index show]

      # Test-only routes: expose person_checklist_item endpoints in test env so request specs
      # can reach the controller without the authenticated route constraint interfering.
      if Rails.env.test?
        post 'checklists/:checklist_id/checklist_items/:id/person_checklist_item', to: 'person_checklist_items#create'
        get  'checklists/:checklist_id/checklist_items/:id/person_checklist_item', to: 'person_checklist_items#show'
      end

      # Preview endpoint for markdown blocks - controller has authentication via before_action
      post 'content/blocks/preview_markdown', to: 'content/blocks#preview_markdown', as: :preview_content_block_markdown

      resources :events, only: %i[index show] do
        member do
          get :show
          get :ics, defaults: { format: :ics }
          post :rsvp_interested
          post :rsvp_going
          delete :rsvp_cancel
        end

        # Per-session (EventOccurrence) actions — lazily creates the
        # occurrence row on first interaction. :occurrence_date is an
        # ISO8601 date (e.g. 2026-08-14), not a persisted record id.
        resources :occurrences, only: %i[update], param: :occurrence_date, controller: 'event_occurrences' do
          member do
            post :rsvp_interested
            post :rsvp_going
            delete :rsvp_cancel
            post :comments
          end
        end
      end

      # Token-based invitation review and actions (public)
      get 'invitations/:token', to: 'invitations#show', as: :invitation
      post 'invitations/:token/accept', to: 'invitations#accept', as: :accept_invitation
      post 'invitations/:token/decline', to: 'invitations#decline', as: :decline_invitation
      resources :posts, only: %i[index show]

      # Configures file list and download paths
      resources :uploads, only: %i[index], path: :f, as: :file do
        member do
          get :download
          get :inline
        end
      end

      # These routes are used for metrics tracking requests
      namespace :metrics do
        resources :link_clicks, only: [:create]
        resources :page_views, only: [:create]
        resources :shares, only: [:create]
        resources :search_queries, only: [:create]
      end

      # Here there be Wizards! For now, only used for the platform setup wizard
      resources :wizards, only: [:show] do
        # Custom route for wizard steps
        get ':wizard_step_definition_id', to: 'wizard_steps#show', as: :step
        patch ':wizard_step_definition_id', to: 'wizard_steps#update'
      end

      scope path: :w do # rubocop:todo Metrics/BlockLength
        scope path: :setup_wizard do
          get '/', to: 'setup_wizard#show', defaults: { wizard_id: 'host_setup' }, as: :setup_wizard
          get 'platform_details', to: 'setup_wizard_steps#platform_details',
                                  defaults: { wizard_id: 'host_setup', wizard_step_definition_id: :platform_details },
                                  as: :setup_wizard_step_platform_details
          post 'create_host_platform', to: 'setup_wizard_steps#create_host_platform',
                                       defaults: {
                                         wizard_id: 'host_setup',
                                         wizard_step_definition_id: :platform_details
                                       },
                                       as: :setup_wizard_step_create_host_platform
          get 'admin_creation', to: 'setup_wizard_steps#admin_creation',
                                defaults: { wizard_id: 'host_setup', wizard_step_definition_id: :admin_creation },
                                as: :setup_wizard_step_admin_creation
          post 'create_admin', to: 'setup_wizard_steps#create_admin',
                               defaults: { wizard_id: 'host_setup', wizard_step_definition_id: :admin_creation },
                               as: :setup_wizard_step_create_admin

          get ':step',
              to: 'setup_wizard_steps#redirect',
              as: 'setup_wizard_step',
              constraints: { step: /platform_details|admin_creation/ }
        end

        # Unlike setup_wizard (a singleton scoped to the host platform), each
        # run gets its own platform-scoped Wizard row, so every step route
        # carries :platform_id — see
        # NewPlatformSetupStepsController#wizard/#target_platform.
        get 'new_platform_setup', to: 'new_platform_setup#start', as: :new_platform_setup

        scope path: 'new_platform_setup/:platform_id' do # rubocop:todo Metrics/BlockLength
          get 'welcome', to: 'new_platform_setup_steps#welcome',
                         defaults: { wizard_step_definition_id: :welcome },
                         as: :new_platform_setup_step_welcome
          post 'welcome', to: 'new_platform_setup_steps#update_welcome',
                          defaults: { wizard_step_definition_id: :welcome },
                          as: :new_platform_setup_step_update_welcome
          get 'platform_identity', to: 'new_platform_setup_steps#platform_identity',
                                   defaults: { wizard_step_definition_id: :platform_identity },
                                   as: :new_platform_setup_step_platform_identity
          post 'platform_identity', to: 'new_platform_setup_steps#create_platform_identity',
                                    defaults: { wizard_step_definition_id: :platform_identity },
                                    as: :new_platform_setup_step_create_platform_identity
          get 'domain', to: 'new_platform_setup_steps#domain',
                        defaults: { wizard_step_definition_id: :domain },
                        as: :new_platform_setup_step_domain
          post 'domain', to: 'new_platform_setup_steps#create_domain',
                         defaults: { wizard_step_definition_id: :domain },
                         as: :new_platform_setup_step_create_domain
          get 'steward_account', to: 'new_platform_setup_steps#steward_account',
                                 defaults: { wizard_step_definition_id: :steward_account },
                                 as: :new_platform_setup_step_steward_account
          post 'steward_account', to: 'new_platform_setup_steps#create_steward_account',
                                  defaults: { wizard_step_definition_id: :steward_account },
                                  as: :new_platform_setup_step_create_steward_account
          get 'invite_members', to: 'new_platform_setup_steps#invite_members',
                                defaults: { wizard_step_definition_id: :invite_members },
                                as: :new_platform_setup_step_invite_members
          post 'invite_members', to: 'new_platform_setup_steps#create_invite_members',
                                 defaults: { wizard_step_definition_id: :invite_members },
                                 as: :new_platform_setup_step_create_invite_members
          get 'seed_import', to: 'new_platform_setup_steps#seed_import',
                             defaults: { wizard_step_definition_id: :seed_import },
                             as: :new_platform_setup_step_seed_import
          post 'seed_import', to: 'new_platform_setup_steps#create_seed_import',
                              defaults: { wizard_step_definition_id: :seed_import },
                              as: :new_platform_setup_step_create_seed_import
          post 'seed_import/confirm', to: 'new_platform_setup_steps#confirm_seed_import',
                                      defaults: { wizard_step_definition_id: :seed_import },
                                      as: :new_platform_setup_step_confirm_seed_import
          get 'review_and_launch', to: 'new_platform_setup_steps#review_and_launch',
                                   defaults: { wizard_step_definition_id: :review_and_launch },
                                   as: :new_platform_setup_step_review_and_launch
          post 'review_and_launch', to: 'new_platform_setup_steps#launch_platform',
                                    defaults: { wizard_step_definition_id: :review_and_launch },
                                    as: :new_platform_setup_step_launch_platform
        end
      end
    end

    unless Rails.env.production?
      get '/404', to: 'application#render_not_found'
      get '/500', to: 'application#render_500'
    end

    # Catch-all route
    # A bare `Accept: */*` (curl, many crawlers) negotiates to Mime::ALL, not HTML.
    get '*path', to: 'pages#show', as: 'render_page', constraints: lambda { |req|
      !req.xhr? && (req.format.html? || req.format == Mime::ALL)
    }

    get 'bt' => 'static_pages#community_engine', as: :community_engine
    get '', to: 'pages#show', defaults: { path: 'home' }, as: :home_page
  end

  # API Authentication routes (JSON-only, no locale requirement)
  # Placed after localized routes to ensure proper controller resolution
  draw :api

  # Sidekiq web UI, for holders of manage_platform_jobs on the host platform (same check as the
  # background jobs screen). The wrapper maps a ?locale= param onto Sidekiq's session locale.
  constraints BetterTogether::HostJobsConstraint.new do
    mount BetterTogether::SidekiqWebLocale.new(Sidekiq::Web) => '/sidekiq', as: :sidekiq_web
  end

  # Catch all requests without a locale and redirect to the default locale.
  # The constraint must check ALL available locales (not just I18n.locale) because
  # locale is set via before_action *after* route matching. Without this, requests
  # like /fr/à-propos-de-nous slip through and become /en/fr/à-propos-de-nous,
  # causing URI::InvalidURIError when ActionDispatch calls URI.parse on the redirect URL.
  # Paths are percent-encoded via BetterTogether::UrlSanitizer — see that module for details.
  get '*path',
      to: redirect { |params, _request|
        path = BetterTogether::UrlSanitizer.encode_path(params[:path])
        "/#{I18n.default_locale}/#{path}"
      },
      constraints: lambda { |req|
        I18n.available_locales.none? { |locale| req.path.start_with?("/#{locale}/") || req.path == "/#{locale}" } and
          !req.path.start_with?('/rails')
      }
  get '', to: redirect("/#{I18n.default_locale}")
end
