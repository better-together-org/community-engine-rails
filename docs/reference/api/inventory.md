# API route inventory

A snapshot of the machine-facing routes at `main` `f3a7fcf8e`, read from the booted dummy application's route table
(route scope set to the application root). It is the starting list for the API contract
([plan](../../implementation/current_plans/api_contract_plan.md)). Once the generator lands, the contract checks replace
this file as the live record.

## Totals

| Group | Routes |
|---|---:|
| v1 endpoints | 161 |
| v1 related-resource routes | 51 |
| v1 relationship routes | 166 |
| Authentication | 18 |
| OAuth and OAuth applications | 14 |
| Federation | 3 |
| Inbound email | 1 |
| Metrics collection | 4 |
| Documentation mounts | 2 |
| Host metrics screens (HTML, out of scope) | 36 |
| **All** | **456** |

A `PUT`/`PATCH` pair that routes to one relationship action is counted once; elsewhere each verb is counted. MCP exposes 27 tools in `app/tools/better_together/mcp/`, which are not routes.

## Why the documentation page fails in host applications

`config/routes.rb` requires `rswag/ui` and `rswag/api` while routes are drawn, which is after boot. Both gems add their
middleware in an engine initializer, and an initializer of an engine loaded after boot never runs. A minimal Rails
application mounting both engines returns **404** for `/docs/index.html` when the gems are required after
`initialize!`, and **200** when required before it. CE's own `Gemfile` lists `rswag`, so `Bundler.require` loads it at
boot and the page works here but not in a host that only depends on `better_together`.

`rswag-ui` sends its own `Content-Security-Policy` header allowing inline scripts, so the policy is not what stops the
page from loading in this version.

## Validator choice

`openapi_first` 4.6 and `committee` 5.7 were tried. The contract checks will use **`openapi_first`**: it supports OpenAPI
3.1, rejects an undeclared response field when the schema sets `additionalProperties: false`, rejects unknown paths and
tracks which operations the specs exercised.

## Routes

### v1 endpoints

| Verb | Path | Controller and action |
|---|---|---|
| GET | `/api/v1/authorships` | `api/v1/authorships#index` |
| POST | `/api/v1/authorships` | `api/v1/authorships#create` |
| DELETE | `/api/v1/authorships/:id` | `api/v1/authorships#destroy` |
| GET | `/api/v1/authorships/:id` | `api/v1/authorships#show` |
| PATCH | `/api/v1/authorships/:id` | `api/v1/authorships#update` |
| PUT | `/api/v1/authorships/:id` | `api/v1/authorships#update` |
| GET | `/api/v1/blocks` | `api/v1/blocks#index` |
| POST | `/api/v1/blocks` | `api/v1/blocks#create` |
| DELETE | `/api/v1/blocks/:id` | `api/v1/blocks#destroy` |
| GET | `/api/v1/blocks/:id` | `api/v1/blocks#show` |
| PATCH | `/api/v1/blocks/:id` | `api/v1/blocks#update` |
| PUT | `/api/v1/blocks/:id` | `api/v1/blocks#update` |
| GET | `/api/v1/communities` | `api/v1/communities#index` |
| POST | `/api/v1/communities` | `api/v1/communities#create` |
| DELETE | `/api/v1/communities/:id` | `api/v1/communities#destroy` |
| GET | `/api/v1/communities/:id` | `api/v1/communities#show` |
| PATCH | `/api/v1/communities/:id` | `api/v1/communities#update` |
| PUT | `/api/v1/communities/:id` | `api/v1/communities#update` |
| GET | `/api/v1/conversations` | `api/v1/conversations#index` |
| POST | `/api/v1/conversations` | `api/v1/conversations#create` |
| GET | `/api/v1/conversations/:id` | `api/v1/conversations#show` |
| PATCH | `/api/v1/conversations/:id` | `api/v1/conversations#update` |
| PUT | `/api/v1/conversations/:id` | `api/v1/conversations#update` |
| GET | `/api/v1/events` | `api/v1/events#index` |
| POST | `/api/v1/events` | `api/v1/events#create` |
| DELETE | `/api/v1/events/:id` | `api/v1/events#destroy` |
| GET | `/api/v1/events/:id` | `api/v1/events#show` |
| PATCH | `/api/v1/events/:id` | `api/v1/events#update` |
| PUT | `/api/v1/events/:id` | `api/v1/events#update` |
| GET | `/api/v1/geography_continents` | `api/v1/geography_continents#index` |
| GET | `/api/v1/geography_continents/:id` | `api/v1/geography_continents#show` |
| GET | `/api/v1/geography_countries` | `api/v1/geography_countries#index` |
| GET | `/api/v1/geography_countries/:id` | `api/v1/geography_countries#show` |
| GET | `/api/v1/geography_regions` | `api/v1/geography_regions#index` |
| GET | `/api/v1/geography_regions/:id` | `api/v1/geography_regions#show` |
| GET | `/api/v1/geography_settlements` | `api/v1/geography_settlements#index` |
| GET | `/api/v1/geography_settlements/:id` | `api/v1/geography_settlements#show` |
| GET | `/api/v1/geography_states` | `api/v1/geography_states#index` |
| GET | `/api/v1/geography_states/:id` | `api/v1/geography_states#show` |
| GET | `/api/v1/invitations` | `api/v1/invitations#index` |
| POST | `/api/v1/invitations` | `api/v1/invitations#create` |
| GET | `/api/v1/invitations/:id` | `api/v1/invitations#show` |
| PATCH | `/api/v1/invitations/:id` | `api/v1/invitations#update` |
| PUT | `/api/v1/invitations/:id` | `api/v1/invitations#update` |
| GET | `/api/v1/joatu_agreements` | `api/v1/joatu_agreements#index` |
| POST | `/api/v1/joatu_agreements` | `api/v1/joatu_agreements#create` |
| GET | `/api/v1/joatu_agreements/:id` | `api/v1/joatu_agreements#show` |
| PATCH | `/api/v1/joatu_agreements/:id` | `api/v1/joatu_agreements#update` |
| PUT | `/api/v1/joatu_agreements/:id` | `api/v1/joatu_agreements#update` |
| POST | `/api/v1/joatu_agreements/:id/accept` | `api/v1/joatu_agreements#accept` |
| POST | `/api/v1/joatu_agreements/:id/cancel` | `api/v1/joatu_agreements#cancel` |
| POST | `/api/v1/joatu_agreements/:id/reject` | `api/v1/joatu_agreements#reject` |
| GET | `/api/v1/joatu_offers` | `api/v1/joatu_offers#index` |
| POST | `/api/v1/joatu_offers` | `api/v1/joatu_offers#create` |
| DELETE | `/api/v1/joatu_offers/:id` | `api/v1/joatu_offers#destroy` |
| GET | `/api/v1/joatu_offers/:id` | `api/v1/joatu_offers#show` |
| PATCH | `/api/v1/joatu_offers/:id` | `api/v1/joatu_offers#update` |
| PUT | `/api/v1/joatu_offers/:id` | `api/v1/joatu_offers#update` |
| GET | `/api/v1/joatu_requests` | `api/v1/joatu_requests#index` |
| POST | `/api/v1/joatu_requests` | `api/v1/joatu_requests#create` |
| DELETE | `/api/v1/joatu_requests/:id` | `api/v1/joatu_requests#destroy` |
| GET | `/api/v1/joatu_requests/:id` | `api/v1/joatu_requests#show` |
| PATCH | `/api/v1/joatu_requests/:id` | `api/v1/joatu_requests#update` |
| PUT | `/api/v1/joatu_requests/:id` | `api/v1/joatu_requests#update` |
| GET | `/api/v1/me/data_exports` | `api/v1/person_data_exports#index` |
| POST | `/api/v1/me/data_exports` | `api/v1/person_data_exports#create` |
| GET | `/api/v1/me/data_exports/:id` | `api/v1/person_data_exports#show` |
| GET | `/api/v1/me/deletion_requests` | `api/v1/person_deletion_requests#index` |
| POST | `/api/v1/me/deletion_requests` | `api/v1/person_deletion_requests#create` |
| DELETE | `/api/v1/me/deletion_requests/:id` | `api/v1/person_deletion_requests#destroy` |
| GET | `/api/v1/membership_requests` | `api/v1/membership_requests#index` |
| POST | `/api/v1/membership_requests` | `api/v1/membership_requests#create` |
| DELETE | `/api/v1/membership_requests/:id` | `api/v1/membership_requests#destroy` |
| GET | `/api/v1/membership_requests/:id` | `api/v1/membership_requests#show` |
| GET | `/api/v1/messages` | `api/v1/messages#index` |
| POST | `/api/v1/messages` | `api/v1/messages#create` |
| GET | `/api/v1/messages/:id` | `api/v1/messages#show` |
| GET | `/api/v1/metrics/summary` | `api/v1/metrics_summary#show` |
| GET | `/api/v1/navigation_areas` | `api/v1/navigation_areas#index` |
| POST | `/api/v1/navigation_areas` | `api/v1/navigation_areas#create` |
| GET | `/api/v1/navigation_areas/:id` | `api/v1/navigation_areas#show` |
| PATCH | `/api/v1/navigation_areas/:id` | `api/v1/navigation_areas#update` |
| PUT | `/api/v1/navigation_areas/:id` | `api/v1/navigation_areas#update` |
| GET | `/api/v1/navigation_items` | `api/v1/navigation_items#index` |
| POST | `/api/v1/navigation_items` | `api/v1/navigation_items#create` |
| DELETE | `/api/v1/navigation_items/:id` | `api/v1/navigation_items#destroy` |
| GET | `/api/v1/navigation_items/:id` | `api/v1/navigation_items#show` |
| PATCH | `/api/v1/navigation_items/:id` | `api/v1/navigation_items#update` |
| PUT | `/api/v1/navigation_items/:id` | `api/v1/navigation_items#update` |
| GET | `/api/v1/notifications` | `api/v1/notifications#index` |
| GET | `/api/v1/notifications/:id` | `api/v1/notifications#show` |
| PATCH | `/api/v1/notifications/:id` | `api/v1/notifications#update` |
| PUT | `/api/v1/notifications/:id` | `api/v1/notifications#update` |
| POST | `/api/v1/notifications/mark_all_read` | `api/v1/notifications#mark_all_read` |
| GET | `/api/v1/page_blocks` | `api/v1/page_blocks#index` |
| POST | `/api/v1/page_blocks` | `api/v1/page_blocks#create` |
| DELETE | `/api/v1/page_blocks/:id` | `api/v1/page_blocks#destroy` |
| GET | `/api/v1/page_blocks/:id` | `api/v1/page_blocks#show` |
| PATCH | `/api/v1/page_blocks/:id` | `api/v1/page_blocks#update` |
| PUT | `/api/v1/page_blocks/:id` | `api/v1/page_blocks#update` |
| GET | `/api/v1/pages` | `api/v1/pages#index` |
| POST | `/api/v1/pages` | `api/v1/pages#create` |
| DELETE | `/api/v1/pages/:id` | `api/v1/pages#destroy` |
| GET | `/api/v1/pages/:id` | `api/v1/pages#show` |
| PATCH | `/api/v1/pages/:id` | `api/v1/pages#update` |
| PUT | `/api/v1/pages/:id` | `api/v1/pages#update` |
| GET | `/api/v1/people` | `api/v1/people#index` |
| POST | `/api/v1/people` | `api/v1/people#create` |
| DELETE | `/api/v1/people/:id` | `api/v1/people#destroy` |
| GET | `/api/v1/people/:id` | `api/v1/people#show` |
| PATCH | `/api/v1/people/:id` | `api/v1/people#update` |
| PUT | `/api/v1/people/:id` | `api/v1/people#update` |
| GET | `/api/v1/people/me` | `api/v1/people#me` |
| GET | `/api/v1/person_blocks` | `api/v1/person_blocks#index` |
| POST | `/api/v1/person_blocks` | `api/v1/person_blocks#create` |
| DELETE | `/api/v1/person_blocks/:id` | `api/v1/person_blocks#destroy` |
| GET | `/api/v1/person_blocks/:id` | `api/v1/person_blocks#show` |
| GET | `/api/v1/person_community_memberships` | `api/v1/person_community_memberships#index` |
| POST | `/api/v1/person_community_memberships` | `api/v1/person_community_memberships#create` |
| GET | `/api/v1/person_community_memberships/:id` | `api/v1/person_community_memberships#show` |
| PATCH | `/api/v1/person_community_memberships/:id` | `api/v1/person_community_memberships#update` |
| PUT | `/api/v1/person_community_memberships/:id` | `api/v1/person_community_memberships#update` |
| GET | `/api/v1/posts` | `api/v1/posts#index` |
| POST | `/api/v1/posts` | `api/v1/posts#create` |
| DELETE | `/api/v1/posts/:id` | `api/v1/posts#destroy` |
| GET | `/api/v1/posts/:id` | `api/v1/posts#show` |
| PATCH | `/api/v1/posts/:id` | `api/v1/posts#update` |
| PUT | `/api/v1/posts/:id` | `api/v1/posts#update` |
| GET | `/api/v1/quota_balances` | `api/v1/quota_balances#index` |
| GET | `/api/v1/quota_balances/:id` | `api/v1/quota_balances#show` |
| GET | `/api/v1/quota_usages` | `api/v1/quota_usages#index` |
| GET | `/api/v1/quota_usages/:id` | `api/v1/quota_usages#show` |
| GET | `/api/v1/quotas` | `api/v1/quotas#index` |
| GET | `/api/v1/quotas/:id` | `api/v1/quotas#show` |
| GET | `/api/v1/robots` | `api/v1/robots#index` |
| POST | `/api/v1/robots` | `api/v1/robots#create` |
| GET | `/api/v1/robots/:id` | `api/v1/robots#show` |
| PATCH | `/api/v1/robots/:id` | `api/v1/robots#update` |
| PUT | `/api/v1/robots/:id` | `api/v1/robots#update` |
| GET | `/api/v1/roles` | `api/v1/roles#index` |
| GET | `/api/v1/roles/:id` | `api/v1/roles#show` |
| GET | `/api/v1/short_links` | `api/v1/short_links#index` |
| POST | `/api/v1/short_links` | `api/v1/short_links#create` |
| DELETE | `/api/v1/short_links/:id` | `api/v1/short_links#destroy` |
| GET | `/api/v1/short_links/:id` | `api/v1/short_links#show` |
| PATCH | `/api/v1/short_links/:id` | `api/v1/short_links#update` |
| PUT | `/api/v1/short_links/:id` | `api/v1/short_links#update` |
| GET | `/api/v1/uploads` | `api/v1/uploads#index` |
| POST | `/api/v1/uploads` | `api/v1/uploads#create` |
| DELETE | `/api/v1/uploads/:id` | `api/v1/uploads#destroy` |
| GET | `/api/v1/uploads/:id` | `api/v1/uploads#show` |
| PATCH | `/api/v1/uploads/:id` | `api/v1/uploads#update` |
| PUT | `/api/v1/uploads/:id` | `api/v1/uploads#update` |
| GET | `/api/v1/webhook_endpoints` | `api/v1/webhook_endpoints#index` |
| POST | `/api/v1/webhook_endpoints` | `api/v1/webhook_endpoints#create` |
| DELETE | `/api/v1/webhook_endpoints/:id` | `api/v1/webhook_endpoints#destroy` |
| GET | `/api/v1/webhook_endpoints/:id` | `api/v1/webhook_endpoints#show` |
| PATCH | `/api/v1/webhook_endpoints/:id` | `api/v1/webhook_endpoints#update` |
| PUT | `/api/v1/webhook_endpoints/:id` | `api/v1/webhook_endpoints#update` |
| POST | `/api/v1/webhook_endpoints/:id/test` | `api/v1/webhook_endpoints#test` |
| POST | `/api/v1/webhooks/receive` | `api/v1/webhooks#receive` |

### v1 related-resource routes

| Verb | Path | Controller and action |
|---|---|---|
| GET | `/api/v1/authorships/:authorship_id/creator` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/blocks/:block_id/creator` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/blocks/:block_id/page_blocks` | `api/v1/page_blocks#index_related_resources` |
| GET | `/api/v1/blocks/:block_id/pages` | `api/v1/pages#index_related_resources` |
| GET | `/api/v1/communities/:community_id/creator` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/communities/:community_id/members` | `api/v1/people#index_related_resources` |
| GET | `/api/v1/communities/:community_id/person_community_memberships` | `api/v1/person_community_memberships#index_related_resources` |
| GET | `/api/v1/conversations/:conversation_id/creator` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/conversations/:conversation_id/messages` | `api/v1/messages#index_related_resources` |
| GET | `/api/v1/conversations/:conversation_id/participants` | `api/v1/people#index_related_resources` |
| GET | `/api/v1/events/:event_id/attendees` | `api/v1/people#index_related_resources` |
| GET | `/api/v1/events/:event_id/creator` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/invitations/:invitation_id/invitee` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/invitations/:invitation_id/inviter` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/invitations/:invitation_id/role` | `api/v1/roles#show_related_resource` |
| GET | `/api/v1/joatu_agreements/:joatu_agreement_id/offer` | `api/v1/joatu_offers#show_related_resource` |
| GET | `/api/v1/joatu_agreements/:joatu_agreement_id/request` | `api/v1/joatu_requests#show_related_resource` |
| GET | `/api/v1/joatu_offers/:joatu_offer_id/agreements` | `api/v1/joatu_agreements#index_related_resources` |
| GET | `/api/v1/joatu_offers/:joatu_offer_id/creator` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/joatu_requests/:joatu_request_id/agreements` | `api/v1/joatu_agreements#index_related_resources` |
| GET | `/api/v1/joatu_requests/:joatu_request_id/creator` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/membership_requests/:membership_request_id/agreements` | `api/v1/joatu_agreements#index_related_resources` |
| GET | `/api/v1/membership_requests/:membership_request_id/creator` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/messages/:message_id/conversation` | `api/v1/conversations#show_related_resource` |
| GET | `/api/v1/messages/:message_id/sender` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/navigation_areas/:navigation_area_id/navigation_items` | `api/v1/navigation_items#index_related_resources` |
| GET | `/api/v1/navigation_items/:navigation_item_id/children` | `api/v1/navigation_items#index_related_resources` |
| GET | `/api/v1/navigation_items/:navigation_item_id/navigation_area` | `api/v1/navigation_areas#show_related_resource` |
| GET | `/api/v1/navigation_items/:navigation_item_id/parent` | `api/v1/navigation_items#show_related_resource` |
| GET | `/api/v1/page_blocks/:page_block_id/block` | `api/v1/blocks#show_related_resource` |
| GET | `/api/v1/page_blocks/:page_block_id/page` | `api/v1/pages#show_related_resource` |
| GET | `/api/v1/pages/:page_id/blocks` | `api/v1/blocks#index_related_resources` |
| GET | `/api/v1/pages/:page_id/community` | `api/v1/communities#show_related_resource` |
| GET | `/api/v1/pages/:page_id/contributions` | `api/v1/authorships#index_related_resources` |
| GET | `/api/v1/pages/:page_id/creator` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/pages/:page_id/page_blocks` | `api/v1/page_blocks#index_related_resources` |
| GET | `/api/v1/pages/:page_id/sidebar_nav` | `api/v1/navigation_areas#show_related_resource` |
| GET | `/api/v1/people/:person_id/communities` | `api/v1/communities#index_related_resources` |
| GET | `/api/v1/people/:person_id/person_community_memberships` | `api/v1/person_community_memberships#index_related_resources` |
| GET | `/api/v1/people/:person_id/user` | `api/v1/users#show_related_resource` |
| GET | `/api/v1/person_blocks/:person_block_id/blocked` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/person_blocks/:person_block_id/blocker` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/person_community_memberships/:person_community_membership_id/joinable` | `api/v1/communities#show_related_resource` |
| GET | `/api/v1/person_community_memberships/:person_community_membership_id/member` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/person_community_memberships/:person_community_membership_id/role` | `api/v1/roles#show_related_resource` |
| GET | `/api/v1/posts/:post_id/creator` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/quota_balances/:quota_balance_id/quota` | `api/v1/quotas#show_related_resource` |
| GET | `/api/v1/quota_usages/:quota_usage_id/quota` | `api/v1/quotas#show_related_resource` |
| GET | `/api/v1/short_links/:short_link_id/creator` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/uploads/:upload_id/creator` | `api/v1/people#show_related_resource` |
| GET | `/api/v1/webhook_endpoints/:webhook_endpoint_id/person` | `api/v1/people#show_related_resource` |

### v1 relationship routes

| Verb | Path | Controller and action |
|---|---|---|
| DELETE | `/api/v1/authorships/:authorship_id/relationships/creator` | `api/v1/authorships#destroy_relationship` |
| GET | `/api/v1/authorships/:authorship_id/relationships/creator` | `api/v1/authorships#show_relationship` |
| PUT|PATCH | `/api/v1/authorships/:authorship_id/relationships/creator` | `api/v1/authorships#update_relationship` |
| DELETE | `/api/v1/blocks/:block_id/relationships/creator` | `api/v1/blocks#destroy_relationship` |
| GET | `/api/v1/blocks/:block_id/relationships/creator` | `api/v1/blocks#show_relationship` |
| PUT|PATCH | `/api/v1/blocks/:block_id/relationships/creator` | `api/v1/blocks#update_relationship` |
| DELETE | `/api/v1/blocks/:block_id/relationships/page_blocks` | `api/v1/blocks#destroy_relationship` |
| GET | `/api/v1/blocks/:block_id/relationships/page_blocks` | `api/v1/blocks#show_relationship` |
| POST | `/api/v1/blocks/:block_id/relationships/page_blocks` | `api/v1/blocks#create_relationship` |
| PUT|PATCH | `/api/v1/blocks/:block_id/relationships/page_blocks` | `api/v1/blocks#update_relationship` |
| DELETE | `/api/v1/blocks/:block_id/relationships/pages` | `api/v1/blocks#destroy_relationship` |
| GET | `/api/v1/blocks/:block_id/relationships/pages` | `api/v1/blocks#show_relationship` |
| POST | `/api/v1/blocks/:block_id/relationships/pages` | `api/v1/blocks#create_relationship` |
| PUT|PATCH | `/api/v1/blocks/:block_id/relationships/pages` | `api/v1/blocks#update_relationship` |
| DELETE | `/api/v1/communities/:community_id/relationships/creator` | `api/v1/communities#destroy_relationship` |
| GET | `/api/v1/communities/:community_id/relationships/creator` | `api/v1/communities#show_relationship` |
| PUT|PATCH | `/api/v1/communities/:community_id/relationships/creator` | `api/v1/communities#update_relationship` |
| DELETE | `/api/v1/communities/:community_id/relationships/members` | `api/v1/communities#destroy_relationship` |
| GET | `/api/v1/communities/:community_id/relationships/members` | `api/v1/communities#show_relationship` |
| POST | `/api/v1/communities/:community_id/relationships/members` | `api/v1/communities#create_relationship` |
| PUT|PATCH | `/api/v1/communities/:community_id/relationships/members` | `api/v1/communities#update_relationship` |
| DELETE | `/api/v1/communities/:community_id/relationships/person_community_memberships` | `api/v1/communities#destroy_relationship` |
| GET | `/api/v1/communities/:community_id/relationships/person_community_memberships` | `api/v1/communities#show_relationship` |
| POST | `/api/v1/communities/:community_id/relationships/person_community_memberships` | `api/v1/communities#create_relationship` |
| PUT|PATCH | `/api/v1/communities/:community_id/relationships/person_community_memberships` | `api/v1/communities#update_relationship` |
| DELETE | `/api/v1/conversations/:conversation_id/relationships/creator` | `api/v1/conversations#destroy_relationship` |
| GET | `/api/v1/conversations/:conversation_id/relationships/creator` | `api/v1/conversations#show_relationship` |
| PUT|PATCH | `/api/v1/conversations/:conversation_id/relationships/creator` | `api/v1/conversations#update_relationship` |
| DELETE | `/api/v1/conversations/:conversation_id/relationships/messages` | `api/v1/conversations#destroy_relationship` |
| GET | `/api/v1/conversations/:conversation_id/relationships/messages` | `api/v1/conversations#show_relationship` |
| POST | `/api/v1/conversations/:conversation_id/relationships/messages` | `api/v1/conversations#create_relationship` |
| PUT|PATCH | `/api/v1/conversations/:conversation_id/relationships/messages` | `api/v1/conversations#update_relationship` |
| DELETE | `/api/v1/conversations/:conversation_id/relationships/participants` | `api/v1/conversations#destroy_relationship` |
| GET | `/api/v1/conversations/:conversation_id/relationships/participants` | `api/v1/conversations#show_relationship` |
| POST | `/api/v1/conversations/:conversation_id/relationships/participants` | `api/v1/conversations#create_relationship` |
| PUT|PATCH | `/api/v1/conversations/:conversation_id/relationships/participants` | `api/v1/conversations#update_relationship` |
| DELETE | `/api/v1/events/:event_id/relationships/attendees` | `api/v1/events#destroy_relationship` |
| GET | `/api/v1/events/:event_id/relationships/attendees` | `api/v1/events#show_relationship` |
| POST | `/api/v1/events/:event_id/relationships/attendees` | `api/v1/events#create_relationship` |
| PUT|PATCH | `/api/v1/events/:event_id/relationships/attendees` | `api/v1/events#update_relationship` |
| DELETE | `/api/v1/events/:event_id/relationships/creator` | `api/v1/events#destroy_relationship` |
| GET | `/api/v1/events/:event_id/relationships/creator` | `api/v1/events#show_relationship` |
| PUT|PATCH | `/api/v1/events/:event_id/relationships/creator` | `api/v1/events#update_relationship` |
| DELETE | `/api/v1/invitations/:invitation_id/relationships/invitee` | `api/v1/invitations#destroy_relationship` |
| GET | `/api/v1/invitations/:invitation_id/relationships/invitee` | `api/v1/invitations#show_relationship` |
| PUT|PATCH | `/api/v1/invitations/:invitation_id/relationships/invitee` | `api/v1/invitations#update_relationship` |
| DELETE | `/api/v1/invitations/:invitation_id/relationships/inviter` | `api/v1/invitations#destroy_relationship` |
| GET | `/api/v1/invitations/:invitation_id/relationships/inviter` | `api/v1/invitations#show_relationship` |
| PUT|PATCH | `/api/v1/invitations/:invitation_id/relationships/inviter` | `api/v1/invitations#update_relationship` |
| DELETE | `/api/v1/invitations/:invitation_id/relationships/role` | `api/v1/invitations#destroy_relationship` |
| GET | `/api/v1/invitations/:invitation_id/relationships/role` | `api/v1/invitations#show_relationship` |
| PUT|PATCH | `/api/v1/invitations/:invitation_id/relationships/role` | `api/v1/invitations#update_relationship` |
| DELETE | `/api/v1/joatu_agreements/:joatu_agreement_id/relationships/offer` | `api/v1/joatu_agreements#destroy_relationship` |
| GET | `/api/v1/joatu_agreements/:joatu_agreement_id/relationships/offer` | `api/v1/joatu_agreements#show_relationship` |
| PUT|PATCH | `/api/v1/joatu_agreements/:joatu_agreement_id/relationships/offer` | `api/v1/joatu_agreements#update_relationship` |
| DELETE | `/api/v1/joatu_agreements/:joatu_agreement_id/relationships/request` | `api/v1/joatu_agreements#destroy_relationship` |
| GET | `/api/v1/joatu_agreements/:joatu_agreement_id/relationships/request` | `api/v1/joatu_agreements#show_relationship` |
| PUT|PATCH | `/api/v1/joatu_agreements/:joatu_agreement_id/relationships/request` | `api/v1/joatu_agreements#update_relationship` |
| DELETE | `/api/v1/joatu_offers/:joatu_offer_id/relationships/agreements` | `api/v1/joatu_offers#destroy_relationship` |
| GET | `/api/v1/joatu_offers/:joatu_offer_id/relationships/agreements` | `api/v1/joatu_offers#show_relationship` |
| POST | `/api/v1/joatu_offers/:joatu_offer_id/relationships/agreements` | `api/v1/joatu_offers#create_relationship` |
| PUT|PATCH | `/api/v1/joatu_offers/:joatu_offer_id/relationships/agreements` | `api/v1/joatu_offers#update_relationship` |
| DELETE | `/api/v1/joatu_offers/:joatu_offer_id/relationships/creator` | `api/v1/joatu_offers#destroy_relationship` |
| GET | `/api/v1/joatu_offers/:joatu_offer_id/relationships/creator` | `api/v1/joatu_offers#show_relationship` |
| PUT|PATCH | `/api/v1/joatu_offers/:joatu_offer_id/relationships/creator` | `api/v1/joatu_offers#update_relationship` |
| DELETE | `/api/v1/joatu_requests/:joatu_request_id/relationships/agreements` | `api/v1/joatu_requests#destroy_relationship` |
| GET | `/api/v1/joatu_requests/:joatu_request_id/relationships/agreements` | `api/v1/joatu_requests#show_relationship` |
| POST | `/api/v1/joatu_requests/:joatu_request_id/relationships/agreements` | `api/v1/joatu_requests#create_relationship` |
| PUT|PATCH | `/api/v1/joatu_requests/:joatu_request_id/relationships/agreements` | `api/v1/joatu_requests#update_relationship` |
| DELETE | `/api/v1/joatu_requests/:joatu_request_id/relationships/creator` | `api/v1/joatu_requests#destroy_relationship` |
| GET | `/api/v1/joatu_requests/:joatu_request_id/relationships/creator` | `api/v1/joatu_requests#show_relationship` |
| PUT|PATCH | `/api/v1/joatu_requests/:joatu_request_id/relationships/creator` | `api/v1/joatu_requests#update_relationship` |
| DELETE | `/api/v1/membership_requests/:membership_request_id/relationships/agreements` | `api/v1/membership_requests#destroy_relationship` |
| GET | `/api/v1/membership_requests/:membership_request_id/relationships/agreements` | `api/v1/membership_requests#show_relationship` |
| POST | `/api/v1/membership_requests/:membership_request_id/relationships/agreements` | `api/v1/membership_requests#create_relationship` |
| PUT|PATCH | `/api/v1/membership_requests/:membership_request_id/relationships/agreements` | `api/v1/membership_requests#update_relationship` |
| DELETE | `/api/v1/membership_requests/:membership_request_id/relationships/creator` | `api/v1/membership_requests#destroy_relationship` |
| GET | `/api/v1/membership_requests/:membership_request_id/relationships/creator` | `api/v1/membership_requests#show_relationship` |
| PUT|PATCH | `/api/v1/membership_requests/:membership_request_id/relationships/creator` | `api/v1/membership_requests#update_relationship` |
| DELETE | `/api/v1/messages/:message_id/relationships/conversation` | `api/v1/messages#destroy_relationship` |
| GET | `/api/v1/messages/:message_id/relationships/conversation` | `api/v1/messages#show_relationship` |
| PUT|PATCH | `/api/v1/messages/:message_id/relationships/conversation` | `api/v1/messages#update_relationship` |
| DELETE | `/api/v1/messages/:message_id/relationships/sender` | `api/v1/messages#destroy_relationship` |
| GET | `/api/v1/messages/:message_id/relationships/sender` | `api/v1/messages#show_relationship` |
| PUT|PATCH | `/api/v1/messages/:message_id/relationships/sender` | `api/v1/messages#update_relationship` |
| DELETE | `/api/v1/navigation_areas/:navigation_area_id/relationships/navigation_items` | `api/v1/navigation_areas#destroy_relationship` |
| GET | `/api/v1/navigation_areas/:navigation_area_id/relationships/navigation_items` | `api/v1/navigation_areas#show_relationship` |
| POST | `/api/v1/navigation_areas/:navigation_area_id/relationships/navigation_items` | `api/v1/navigation_areas#create_relationship` |
| PUT|PATCH | `/api/v1/navigation_areas/:navigation_area_id/relationships/navigation_items` | `api/v1/navigation_areas#update_relationship` |
| DELETE | `/api/v1/navigation_items/:navigation_item_id/relationships/children` | `api/v1/navigation_items#destroy_relationship` |
| GET | `/api/v1/navigation_items/:navigation_item_id/relationships/children` | `api/v1/navigation_items#show_relationship` |
| POST | `/api/v1/navigation_items/:navigation_item_id/relationships/children` | `api/v1/navigation_items#create_relationship` |
| PUT|PATCH | `/api/v1/navigation_items/:navigation_item_id/relationships/children` | `api/v1/navigation_items#update_relationship` |
| DELETE | `/api/v1/navigation_items/:navigation_item_id/relationships/navigation_area` | `api/v1/navigation_items#destroy_relationship` |
| GET | `/api/v1/navigation_items/:navigation_item_id/relationships/navigation_area` | `api/v1/navigation_items#show_relationship` |
| PUT|PATCH | `/api/v1/navigation_items/:navigation_item_id/relationships/navigation_area` | `api/v1/navigation_items#update_relationship` |
| DELETE | `/api/v1/navigation_items/:navigation_item_id/relationships/parent` | `api/v1/navigation_items#destroy_relationship` |
| GET | `/api/v1/navigation_items/:navigation_item_id/relationships/parent` | `api/v1/navigation_items#show_relationship` |
| PUT|PATCH | `/api/v1/navigation_items/:navigation_item_id/relationships/parent` | `api/v1/navigation_items#update_relationship` |
| DELETE | `/api/v1/page_blocks/:page_block_id/relationships/block` | `api/v1/page_blocks#destroy_relationship` |
| GET | `/api/v1/page_blocks/:page_block_id/relationships/block` | `api/v1/page_blocks#show_relationship` |
| PUT|PATCH | `/api/v1/page_blocks/:page_block_id/relationships/block` | `api/v1/page_blocks#update_relationship` |
| DELETE | `/api/v1/page_blocks/:page_block_id/relationships/page` | `api/v1/page_blocks#destroy_relationship` |
| GET | `/api/v1/page_blocks/:page_block_id/relationships/page` | `api/v1/page_blocks#show_relationship` |
| PUT|PATCH | `/api/v1/page_blocks/:page_block_id/relationships/page` | `api/v1/page_blocks#update_relationship` |
| DELETE | `/api/v1/pages/:page_id/relationships/blocks` | `api/v1/pages#destroy_relationship` |
| GET | `/api/v1/pages/:page_id/relationships/blocks` | `api/v1/pages#show_relationship` |
| POST | `/api/v1/pages/:page_id/relationships/blocks` | `api/v1/pages#create_relationship` |
| PUT|PATCH | `/api/v1/pages/:page_id/relationships/blocks` | `api/v1/pages#update_relationship` |
| DELETE | `/api/v1/pages/:page_id/relationships/community` | `api/v1/pages#destroy_relationship` |
| GET | `/api/v1/pages/:page_id/relationships/community` | `api/v1/pages#show_relationship` |
| PUT|PATCH | `/api/v1/pages/:page_id/relationships/community` | `api/v1/pages#update_relationship` |
| DELETE | `/api/v1/pages/:page_id/relationships/contributions` | `api/v1/pages#destroy_relationship` |
| GET | `/api/v1/pages/:page_id/relationships/contributions` | `api/v1/pages#show_relationship` |
| POST | `/api/v1/pages/:page_id/relationships/contributions` | `api/v1/pages#create_relationship` |
| PUT|PATCH | `/api/v1/pages/:page_id/relationships/contributions` | `api/v1/pages#update_relationship` |
| DELETE | `/api/v1/pages/:page_id/relationships/creator` | `api/v1/pages#destroy_relationship` |
| GET | `/api/v1/pages/:page_id/relationships/creator` | `api/v1/pages#show_relationship` |
| PUT|PATCH | `/api/v1/pages/:page_id/relationships/creator` | `api/v1/pages#update_relationship` |
| DELETE | `/api/v1/pages/:page_id/relationships/page_blocks` | `api/v1/pages#destroy_relationship` |
| GET | `/api/v1/pages/:page_id/relationships/page_blocks` | `api/v1/pages#show_relationship` |
| POST | `/api/v1/pages/:page_id/relationships/page_blocks` | `api/v1/pages#create_relationship` |
| PUT|PATCH | `/api/v1/pages/:page_id/relationships/page_blocks` | `api/v1/pages#update_relationship` |
| DELETE | `/api/v1/pages/:page_id/relationships/sidebar_nav` | `api/v1/pages#destroy_relationship` |
| GET | `/api/v1/pages/:page_id/relationships/sidebar_nav` | `api/v1/pages#show_relationship` |
| PUT|PATCH | `/api/v1/pages/:page_id/relationships/sidebar_nav` | `api/v1/pages#update_relationship` |
| DELETE | `/api/v1/people/:person_id/relationships/communities` | `api/v1/people#destroy_relationship` |
| GET | `/api/v1/people/:person_id/relationships/communities` | `api/v1/people#show_relationship` |
| POST | `/api/v1/people/:person_id/relationships/communities` | `api/v1/people#create_relationship` |
| PUT|PATCH | `/api/v1/people/:person_id/relationships/communities` | `api/v1/people#update_relationship` |
| DELETE | `/api/v1/people/:person_id/relationships/person_community_memberships` | `api/v1/people#destroy_relationship` |
| GET | `/api/v1/people/:person_id/relationships/person_community_memberships` | `api/v1/people#show_relationship` |
| POST | `/api/v1/people/:person_id/relationships/person_community_memberships` | `api/v1/people#create_relationship` |
| PUT|PATCH | `/api/v1/people/:person_id/relationships/person_community_memberships` | `api/v1/people#update_relationship` |
| DELETE | `/api/v1/people/:person_id/relationships/user` | `api/v1/people#destroy_relationship` |
| GET | `/api/v1/people/:person_id/relationships/user` | `api/v1/people#show_relationship` |
| PUT|PATCH | `/api/v1/people/:person_id/relationships/user` | `api/v1/people#update_relationship` |
| DELETE | `/api/v1/person_blocks/:person_block_id/relationships/blocked` | `api/v1/person_blocks#destroy_relationship` |
| GET | `/api/v1/person_blocks/:person_block_id/relationships/blocked` | `api/v1/person_blocks#show_relationship` |
| PUT|PATCH | `/api/v1/person_blocks/:person_block_id/relationships/blocked` | `api/v1/person_blocks#update_relationship` |
| DELETE | `/api/v1/person_blocks/:person_block_id/relationships/blocker` | `api/v1/person_blocks#destroy_relationship` |
| GET | `/api/v1/person_blocks/:person_block_id/relationships/blocker` | `api/v1/person_blocks#show_relationship` |
| PUT|PATCH | `/api/v1/person_blocks/:person_block_id/relationships/blocker` | `api/v1/person_blocks#update_relationship` |
| DELETE | `/api/v1/person_community_memberships/:person_community_membership_id/relationships/joinable` | `api/v1/person_community_memberships#destroy_relationship` |
| GET | `/api/v1/person_community_memberships/:person_community_membership_id/relationships/joinable` | `api/v1/person_community_memberships#show_relationship` |
| PUT|PATCH | `/api/v1/person_community_memberships/:person_community_membership_id/relationships/joinable` | `api/v1/person_community_memberships#update_relationship` |
| DELETE | `/api/v1/person_community_memberships/:person_community_membership_id/relationships/member` | `api/v1/person_community_memberships#destroy_relationship` |
| GET | `/api/v1/person_community_memberships/:person_community_membership_id/relationships/member` | `api/v1/person_community_memberships#show_relationship` |
| PUT|PATCH | `/api/v1/person_community_memberships/:person_community_membership_id/relationships/member` | `api/v1/person_community_memberships#update_relationship` |
| DELETE | `/api/v1/person_community_memberships/:person_community_membership_id/relationships/role` | `api/v1/person_community_memberships#destroy_relationship` |
| GET | `/api/v1/person_community_memberships/:person_community_membership_id/relationships/role` | `api/v1/person_community_memberships#show_relationship` |
| PUT|PATCH | `/api/v1/person_community_memberships/:person_community_membership_id/relationships/role` | `api/v1/person_community_memberships#update_relationship` |
| DELETE | `/api/v1/posts/:post_id/relationships/creator` | `api/v1/posts#destroy_relationship` |
| GET | `/api/v1/posts/:post_id/relationships/creator` | `api/v1/posts#show_relationship` |
| PUT|PATCH | `/api/v1/posts/:post_id/relationships/creator` | `api/v1/posts#update_relationship` |
| GET | `/api/v1/quota_balances/:quota_balance_id/relationships/quota` | `api/v1/quota_balances#show_relationship` |
| GET | `/api/v1/quota_usages/:quota_usage_id/relationships/quota` | `api/v1/quota_usages#show_relationship` |
| DELETE | `/api/v1/short_links/:short_link_id/relationships/creator` | `api/v1/short_links#destroy_relationship` |
| GET | `/api/v1/short_links/:short_link_id/relationships/creator` | `api/v1/short_links#show_relationship` |
| PUT|PATCH | `/api/v1/short_links/:short_link_id/relationships/creator` | `api/v1/short_links#update_relationship` |
| DELETE | `/api/v1/uploads/:upload_id/relationships/creator` | `api/v1/uploads#destroy_relationship` |
| GET | `/api/v1/uploads/:upload_id/relationships/creator` | `api/v1/uploads#show_relationship` |
| PUT|PATCH | `/api/v1/uploads/:upload_id/relationships/creator` | `api/v1/uploads#update_relationship` |
| DELETE | `/api/v1/webhook_endpoints/:webhook_endpoint_id/relationships/person` | `api/v1/webhook_endpoints#destroy_relationship` |
| GET | `/api/v1/webhook_endpoints/:webhook_endpoint_id/relationships/person` | `api/v1/webhook_endpoints#show_relationship` |
| PUT|PATCH | `/api/v1/webhook_endpoints/:webhook_endpoint_id/relationships/person` | `api/v1/webhook_endpoints#update_relationship` |

### Authentication

| Verb | Path | Controller and action |
|---|---|---|
| GET | `/api/auth/confirmation` | `api/auth/confirmations#show` |
| POST | `/api/auth/confirmation` | `api/auth/confirmations#create` |
| GET | `/api/auth/confirmation/new` | `api/auth/confirmations#new` |
| PATCH | `/api/auth/password` | `api/auth/passwords#update` |
| POST | `/api/auth/password` | `api/auth/passwords#create` |
| PUT | `/api/auth/password` | `api/auth/passwords#update` |
| GET | `/api/auth/password/edit` | `api/auth/passwords#edit` |
| GET | `/api/auth/password/new` | `api/auth/passwords#new` |
| GET | `/api/auth/sign-in` | `api/auth/sessions#new` |
| POST | `/api/auth/sign-in` | `api/auth/sessions#create` |
| DELETE | `/api/auth/sign-out` | `api/auth/sessions#destroy` |
| DELETE | `/api/auth/sign-up` | `api/auth/registrations#destroy` |
| PATCH | `/api/auth/sign-up` | `api/auth/registrations#update` |
| POST | `/api/auth/sign-up` | `api/auth/registrations#create` |
| PUT | `/api/auth/sign-up` | `api/auth/registrations#update` |
| GET | `/api/auth/sign-up/cancel` | `api/auth/registrations#cancel` |
| GET | `/api/auth/sign-up/edit` | `api/auth/registrations#edit` |
| GET | `/api/auth/sign-up/sign_up` | `api/auth/registrations#new` |

### OAuth and OAuth applications

| Verb | Path | Controller and action |
|---|---|---|
| DELETE | `/api/oauth/authorize` | `api/doorkeeper/authorizations#destroy` |
| GET | `/api/oauth/authorize` | `api/doorkeeper/authorizations#new` |
| POST | `/api/oauth/authorize` | `api/doorkeeper/authorizations#create` |
| GET | `/api/oauth/authorize/native` | `api/doorkeeper/authorizations#show` |
| POST | `/api/oauth/introspect` | `api/doorkeeper/tokens#introspect` |
| POST | `/api/oauth/revoke` | `api/doorkeeper/tokens#revoke` |
| POST | `/api/oauth/token` | `api/doorkeeper/tokens#create` |
| GET | `/api/oauth/token/info` | `api/doorkeeper/token_info#show` |
| GET | `/api/oauth_applications` | `api/oauth/applications#index` |
| POST | `/api/oauth_applications` | `api/oauth/applications#create` |
| DELETE | `/api/oauth_applications/:id` | `api/oauth/applications#destroy` |
| GET | `/api/oauth_applications/:id` | `api/oauth/applications#show` |
| PATCH | `/api/oauth_applications/:id` | `api/oauth/applications#update` |
| PUT | `/api/oauth_applications/:id` | `api/oauth/applications#update` |

### Federation

| Verb | Path | Controller and action |
|---|---|---|
| GET | `/:locale/federation/content_feed` | `federation/content_feed#show` |
| GET | `/:locale/federation/linked_seeds` | `federation/linked_seeds#index` |
| POST | `/:locale/federation/oauth/token` | `federation/oauth_tokens#create` |

### Inbound email

| Verb | Path | Controller and action |
|---|---|---|
| POST | `/inbound-email/relay` | `inbound_emails#create` |

### Metrics collection

| Verb | Path | Controller and action |
|---|---|---|
| POST | `/:locale/metrics/link_clicks` | `metrics/link_clicks#create` |
| POST | `/:locale/metrics/page_views` | `metrics/page_views#create` |
| POST | `/:locale/metrics/search_queries` | `metrics/search_queries#create` |
| POST | `/:locale/metrics/shares` | `metrics/shares#create` |

### Documentation mounts

| Verb | Path | Controller and action |
|---|---|---|
| any | `/api/docs` | `Rswag::Ui::Engine` |
| any | `/api/docs` | `Rswag::Api::Engine` |

### Host metrics screens (HTML, out of scope)

| Verb | Path | Controller and action |
|---|---|---|
| GET | `/:locale/host/metrics/link_checker_reports` | `metrics/link_checker_reports#index` |
| POST | `/:locale/host/metrics/link_checker_reports` | `metrics/link_checker_reports#create` |
| GET | `/:locale/host/metrics/link_checker_reports/:id/download` | `metrics/link_checker_reports#download` |
| GET | `/:locale/host/metrics/link_checker_reports/new` | `metrics/link_checker_reports#new` |
| GET | `/:locale/host/metrics/link_click_reports` | `metrics/link_click_reports#index` |
| POST | `/:locale/host/metrics/link_click_reports` | `metrics/link_click_reports#create` |
| GET | `/:locale/host/metrics/link_click_reports/:id/download` | `metrics/link_click_reports#download` |
| GET | `/:locale/host/metrics/link_click_reports/new` | `metrics/link_click_reports#new` |
| GET | `/:locale/host/metrics/page_view_reports` | `metrics/page_view_reports#index` |
| POST | `/:locale/host/metrics/page_view_reports` | `metrics/page_view_reports#create` |
| GET | `/:locale/host/metrics/page_view_reports/:id/download` | `metrics/page_view_reports#download` |
| GET | `/:locale/host/metrics/page_view_reports/new` | `metrics/page_view_reports#new` |
| GET | `/:locale/host/metrics/reports` | `metrics/reports#index` |
| GET | `/:locale/host/metrics/reports/downloads_by_file_data` | `metrics/reports#downloads_by_file_data` |
| GET | `/:locale/host/metrics/reports/failures_daily_data` | `metrics/reports#failures_daily_data` |
| GET | `/:locale/host/metrics/reports/invalid_by_host_data` | `metrics/reports#invalid_by_host_data` |
| GET | `/:locale/host/metrics/reports/link_clicks_by_url_data` | `metrics/reports#link_clicks_by_url_data` |
| GET | `/:locale/host/metrics/reports/link_clicks_daily_data` | `metrics/reports#link_clicks_daily_data` |
| GET | `/:locale/host/metrics/reports/links_by_host_data` | `metrics/reports#links_by_host_data` |
| GET | `/:locale/host/metrics/reports/page_views_by_url_data` | `metrics/reports#page_views_by_url_data` |
| GET | `/:locale/host/metrics/reports/page_views_daily_data` | `metrics/reports#page_views_daily_data` |
| GET | `/:locale/host/metrics/reports/search_health_data` | `metrics/reports#search_health_data` |
| GET | `/:locale/host/metrics/reports/search_health_panel` | `metrics/reports#search_health_panel` |
| GET | `/:locale/host/metrics/reports/search_queries_by_term_data` | `metrics/reports#search_queries_by_term_data` |
| GET | `/:locale/host/metrics/reports/search_queries_daily_data` | `metrics/reports#search_queries_daily_data` |
| GET | `/:locale/host/metrics/reports/shares_by_platform_data` | `metrics/reports#shares_by_platform_data` |
| GET | `/:locale/host/metrics/reports/shares_by_url_and_platform_data` | `metrics/reports#shares_by_url_and_platform_data` |
| GET | `/:locale/host/metrics/reports/user_accounts_daily_data` | `metrics/reports#user_accounts_daily_data` |
| GET | `/:locale/host/metrics/reports/user_confirmation_rate_data` | `metrics/reports#user_confirmation_rate_data` |
| GET | `/:locale/host/metrics/reports/user_cumulative_growth_data` | `metrics/reports#user_cumulative_growth_data` |
| GET | `/:locale/host/metrics/reports/user_registration_sources_data` | `metrics/reports#user_registration_sources_data` |
| GET | `/:locale/host/metrics/user_account_reports` | `metrics/user_account_reports#index` |
| POST | `/:locale/host/metrics/user_account_reports` | `metrics/user_account_reports#create` |
| DELETE | `/:locale/host/metrics/user_account_reports/:id` | `metrics/user_account_reports#destroy` |
| GET | `/:locale/host/metrics/user_account_reports/:id/download` | `metrics/user_account_reports#download` |
| GET | `/:locale/host/metrics/user_account_reports/new` | `metrics/user_account_reports#new` |
