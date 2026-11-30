# frozen_string_literal: true

# Billing routes, loaded from config/routes.rb with `draw :billing` (the same way
# `draw :api` loads config/routes/api.rb). Every billing route lives here: the Pay
# engine mount and the Community Engine billing routes.
#
# This file is drawn just BEFORE the localized `scope ':locale'` block in
# routes.rb, not after it: that block ends in a catch-all
# `get '*path', to: 'pages#show'` for HTML, so billing HTML routes drawn after it
# would never be reached.

# Processor webhooks. Not localized and not behind sign-in: the processor calls
# this endpoint, and Pay verifies the request signature.
#
# Mounted only when the host switched billing on (BT_BILLING_ENABLED) and a processor gem is installed
# (Pay draws its webhook routes only then, so without one there is nothing to receive). With billing
# off the address is not mounted at all and answers 404. And only the webhook
# endpoints are reachable: Pay's engine also serves GET /payments/:id, an
# unauthenticated page that calls the processor API with the host's key for a
# caller-supplied id. Community Engine's checkout is processor-hosted and does not
# use that page, so it stays closed until a feature needs it (buyers are sent to
# billing/orders/:id/pay instead, which is signed in and checks the order).
#
# The constraint sees the path AFTER the mount point: a mounted app's `path_info` is
# rewritten to the remainder before constraints run, so '/pay/webhooks/stripe' arrives
# as '/webhooks/stripe'. Testing for '/pay/webhooks/' here would 404 every webhook.
if BetterTogether::Billing::Configuration.requested? &&
   [Pay::Stripe, Pay::Braintree, Pay::PaddleBilling, Pay::PaddleClassic, Pay::LemonSqueezy].any?(&:enabled?)
  mount Pay::Engine, at: '/pay', constraints: ->(request) { request.path_info.start_with?('/webhooks/') }
end

# What a billing owner can manage. Declared as a concern so a community-scoped mount
# (`resources :communities, only: [] { concerns :billing_plans }`) can reuse it later.
# Not nested under the host dashboard and carrying no route-level permission check:
# access is sign-in plus Pundit on the billing owner (see Billing::OwnerScoped).
concern :billing_plans do # rubocop:disable Metrics/BlockLength
  namespace :billing do # rubocop:disable Metrics/BlockLength
    resources :plans, except: :destroy do
      member do
        post :sync
        get :snapshot
      end
    end
    # What a platform sells once (a storage top-up, a one-off add-on): products, their prices (made and archived, never edited)
    # and what each product includes.
    resources :products, except: :destroy do
      post :sync, on: :member
      # One price per kind can be made primary: the one a buyer is offered first.
      resources :prices, only: %i[new create] do
        patch :archive, on: :member
        patch :make_primary, on: :member
      end
      resources :grants, only: %i[create update destroy]
    end
    resources :processor_options, only: :index
    resources :processor_settings, only: %i[index edit update]
    # Which currencies the platform sells and gives credit in, and the default one.
    resource :currencies, only: %i[edit update], controller: 'currency_settings'
    resources :orders, only: %i[index show] do
      member do
        # Send the buyer to pay through a processor, and take them back (signed in, checked against the order).
        post :pay
        get :checkout_return
        # The buyer gives up an order nothing has been paid toward.
        post :cancel
      end
      # The buyer says they sent a payment made outside the platform. Optional: the seller can confirm without it.
      resource :claim, only: :create, controller: 'order_claims'
      # The buyer adds a payment (the rest, or a part, by any way of paying) to an order that is not fully paid.
      resources :payments, only: :create, controller: 'order_payments'
      # Make the invoice and receipt again in another language.
      resource :documents, only: :create, controller: 'order_documents'
      # Email the buyer their receipt again.
      resource :receipt, only: :create, controller: 'order_receipts'
      # The buyer asks for money back, and can withdraw the request while it waits.
      resources :refund_requests, only: %i[new create] do
        post :cancel, on: :member
      end
    end
    # The steward's queue of refund requests and the decision on each.
    resources :refund_requests, only: %i[index show], controller: 'sale_refund_requests' do
      post :decide, on: :member
    end
    resource :checkout, only: %i[new create]
    resources :agreement_requirements, only: %i[index create edit update destroy] do
      # Put the requirement's agreement in force (a draft agreement keeps checkout closed).
      patch :activate_agreement, on: :member
    end
    resources :sales, only: %i[index show] do
      # Return what was paid toward a sale that will not be completed, then cancel it.
      post :return_payments, on: :member
      post :cancel, on: :member
      # The seller records that they gave money back for a payment made outside the platform.
      resource :refund, only: :create, controller: 'sale_refunds'
      resource :documents, only: :create, controller: 'order_documents'
    end
  end
end

# The searches behind the selects on billing screens, shared by every screen that picks something.
concern :billing_lookups do
  namespace :billing do
    # People of this platform (store credit lookup, buyer of a sale in person).
    resources :people, only: :index
  end
end

# Store credit: a person's own credit and promotion codes, and what a steward can see, give and make.
concern :billing_credit do
  namespace :billing do
    # A person's own store credit, and what a steward can see and give.
    resource :credit, only: :show, controller: 'credits'
    resources :credit_accounts, only: %i[index show]
    resources :credit_grants, only: :create
    # A person redeems a promotion code; a steward makes and switches them.
    resources :promotion_redemptions, only: :create
    resources :promotions, only: %i[index new create] do
      member do
        patch :activate
        patch :deactivate
      end
    end
  end
end

# Host platform operators: webhook events that failed or were dead-lettered, and retrying them.
concern :billing_events do
  namespace :billing do
    resources :events, only: %i[index show] do
      post :replay, on: :member
    end
  end
end

# Subscriptions Community Engine renews: a payer's own, and the platform's subscribers for stewards.
concern :billing_subscriptions do
  namespace :billing do
    resources :subscriptions, only: %i[index show] do
      member do
        patch :cancel
        patch :resume
        post :accept_agreements
        # Choose another plan from the next period, or take the choice back.
        post :change_plan
        # Pay later renewals another way.
        patch :change_method
        delete :change_plan, action: :withdraw_plan_change, as: :withdraw_plan_change
      end
    end
    resources :subscribers, only: %i[index show] do
      member do
        patch :waive
        patch :extend_grace
        patch :cancel
        patch :resume
        patch :move_to_current_price
      end
    end
  end
end

# The buyer's own billing page: one place that gathers their plans, orders, credit and access, and links to each.
concern :billing_hub do
  namespace :billing do
    get '/', to: 'hubs#show', as: :hub
    # Opens the processor's own page for a card and invoices, for people who pay through one.
    resource :portal, only: :create
    # The public catalog sits under /billing/catalog so it cannot meet the /plans page route.
    get 'catalog', to: 'catalog#index', as: :catalog
    get 'catalog/:id', to: 'catalog#show', as: :catalog_plan
    get 'catalog/products/:id', to: 'catalog#product', as: :catalog_product
    # The buyer's own billing addresses, the ones tax is worked out from.
    resources :billing_addresses, only: %i[index create] do
      member { patch :default }
    end
    # Which billing notices are emailed.
    resource :notification_preferences, only: %i[show update]
  end
end

# Hosted billing enablement: a hosted platform's steward accepts the host's billing agreements (/billing/hosted_billing);
# the host's steward sees every hosted platform and can suspend one (/billing/hosted_platforms). A hosted platform's steward also
# sees the plan the platform is on with the host, and how much of it is used (/billing/hosting_plan).
concern :billing_hosted do
  namespace :billing do
    resource :hosted_billing, only: %i[show create], controller: 'hosted_billings'
    resource :hosting_plan, only: :show, controller: 'hosting_plans'
    resources :hosted_platforms, only: :index do
      member do
        patch :suspend
        patch :resume
      end
    end
  end
end

# What a paid plan gives: a steward's list of what a plan includes and the platform's allowances, and a person's own access.
concern :billing_entitlements do
  namespace :billing do
    resources :entitlements, only: :index
    resources :allowances, only: %i[index update]
  end
end

# What a seller has to do about payments made outside the platform (cash, cheque, e-transfer).
# Tax: where the platform is registered to collect it and on what terms.
concern :billing_tax do
  namespace :billing do
    resources :tax_registrations, only: %i[index new create edit update]
  end
end

concern :billing_offline_payments do
  namespace :billing do
    resources :offline_payments, only: :index do
      member do
        patch :receive
        patch :reject
        patch :clear
        patch :bounce
      end
    end
    resource :walk_up_sale, only: %i[new create]
  end
end

# Billing reports on the metrics dashboard: the saved reports and the two chart data endpoints. Same access as the
# metrics routes in routes.rb; the controllers add the billing permission check.
concern :billing_metrics do
  authenticated :user, lambda { |u|
    u.permitted_to?('view_metrics_dashboard') || u.platform_manager?
  } do
    scope path: 'host' do
      namespace :metrics do
        resources :billing_reports, only: %i[index new create destroy] do
          member do
            get :download
          end
        end
        resources :reports, only: [] do
          collection do
            get :billing_revenue_data
            get :billing_tax_by_rate_data
          end
        end
      end
    end
  end
end

# Same locale and base-path scopes as the localized block in routes.rb.
scope ':locale', locale: /#{I18n.available_locales.join('|')}/ do
  scope path: BetterTogether.route_scope_path do
    concerns :billing_hub, :billing_plans, :billing_offline_payments, :billing_credit, :billing_subscriptions,
             :billing_entitlements, :billing_tax, :billing_lookups, :billing_metrics, :billing_events, :billing_hosted
  end
end
