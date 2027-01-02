# Direct visits in browser specs: inventory

561 direct `visit` calls in 195 files on `main`. Generated from the Ruby token stream. Categories are
a first pass from the called path and the following lines; confirm each one when converting it.

## `spec/acceptance_criteria/events_index_spec.rb` (9)

| Line | Category | Call |
|---|---|---|
| 314 | J | `visit '/en/events'` |
| 327 | J | `visit '/en/events'` |
| 342 | J | `visit '/en/events'` |
| 356 | J | `visit '/en/events'` |
| 368 | J | `visit '/en/events'` |
| 380 | J | `visit '/en/events'` |
| 393 | J | `visit '/en/events'` |
| 405 | J | `visit '/en/events?status=draft&order_by=newest&per_page=10'` |
| 422 | J | `visit '/en/events'` |

## `spec/acceptance_criteria/posts_index_spec.rb` (9)

| Line | Category | Call |
|---|---|---|
| 221 | J | `visit '/en/posts'` |
| 227 | J | `visit '/en/posts'` |
| 233 | J | `visit '/en/posts'` |
| 239 | J | `visit '/en/posts'` |
| 245 | J | `visit '/en/posts'` |
| 251 | J | `visit '/en/posts'` |
| 257 | J | `visit '/en/posts'` |
| 263 | J | `visit '/en/posts'` |
| 269 | J | `visit '/en/posts'` |

## `spec/docs_screenshots/better_together/access_mode_panel_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 48 | I | `visit better_together.platform_path(platform, locale: I18n.default_locale)` |
| 75 | I | `visit better_together.community_path(community, locale: I18n.default_locale)` |
| 103 | I | `visit better_together.community_path(community, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/account_deletion_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 70 | F | `visit edit_user_registration_path(locale: I18n.default_locale)` |
| 87 | F | `visit edit_user_registration_path(locale: I18n.default_locale)` |
| 103 | F | `visit new_platform_deletion_request_path(locale: I18n.default_locale)` |
| 114 | F | `visit new_platform_deletion_request_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/agreement_flows_spec.rb` (6)

| Line | Category | Call |
|---|---|---|
| 71 | C | `visit new_user_registration_path(locale: I18n.default_locale)` |
| 82 | C | `visit new_user_registration_path(locale: I18n.default_locale)` |
| 95 | H | `visit agreements_status_path(locale: I18n.default_locale)` |
| 107 | F | `visit new_community_path(locale: I18n.default_locale)` |
| 144 | I | `visit joatu_agreement_path(joatu_agreement, locale: I18n.default_locale)` |
| 208 | F | `visit new_community_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/background_communities_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 55 | I | `visit better_together.community_path(locale:, id: personal.slug)` |
| 61 | H | `visit better_together.communities_path(locale:)` |
| 67 | I | `visit better_together.person_path(person, locale:)` |

## `spec/docs_screenshots/better_together/block_attachments_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 65 | I | `visit better_together.post_path(post_record, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/block_editor_contract_review_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 104 | I | `visit better_together.page_path(hero_page.slug, locale: I18n.default_locale)` |
| 111 | F | `visit better_together.new_content_block_path( locale: I18n.default_locale,` |
| 136 | F | `visit better_together.new_content_block_path( locale: I18n.default_locale,` |

## `spec/docs_screenshots/better_together/breadcrumbs_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 60 | G | `visit better_together.render_page_path(path: 'crumbs-docs', locale: I18n.default_locale)` |
| 82 | G | `visit better_together.render_page_path(path: year.reload.slug, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/category_color_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 46 | F | `visit "/#{I18n.default_locale}/host/categories/#{category.slug}/edit"` |

## `spec/docs_screenshots/better_together/color_mode_toggle_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 41 | H | `visit better_together.settings_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/comment_permission_controls_spec.rb` (7)

| Line | Category | Call |
|---|---|---|
| 77 | E | `visit better_together.post_path(post_record, locale:)` |
| 119 | E | `visit better_together.post_path(post_record, locale:)` |
| 161 | E | `visit better_together.post_path(post_record, locale:)` |
| 206 | E | `visit better_together.edit_post_path(post_record, locale:)` |
| 257 | E | `visit better_together.notifications_path(locale:)` |
| 293 | E | `visit better_together.posts_path(locale:)` |
| 317 | E | `visit "file://#{html_path}"` |

## `spec/docs_screenshots/better_together/community_add_member_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 44 | I | `visit better_together.community_path(locale:, id: community.slug)` |

## `spec/docs_screenshots/better_together/community_marks_spec.rb` (6)

| Line | Category | Call |
|---|---|---|
| 74 | H | `visit better_together.communities_path(locale:)` |
| 85 | H | `visit better_together.communities_path(locale:)` |
| 95 | H | `visit better_together.events_path(locale:)` |
| 106 | H | `visit better_together.events_path(locale:)` |
| 116 | H | `visit better_together.posts_path(locale:)` |
| 127 | H | `visit better_together.posts_path(locale:)` |

## `spec/docs_screenshots/better_together/community_privacy_review_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 35 | F | `visit better_together.edit_checklist_path(checklist, locale: I18n.default_locale)` |
| 67 | I | `visit better_together.community_path(community, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/community_show_hooks_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 62 | I | `visit better_together.community_path(community, locale:)` |

## `spec/docs_screenshots/better_together/community_show_tabs_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 53 | I | `visit better_together.community_path(locale:, id: community.slug)` |

## `spec/docs_screenshots/better_together/consent_banner_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 42 | C | `visit better_together.new_user_session_path(locale:)` |

## `spec/docs_screenshots/better_together/content_reporting_actions_spec.rb` (6)

| Line | Category | Call |
|---|---|---|
| 86 | I | `visit better_together.post_path(post_record, locale:)` |
| 114 | I | `visit better_together.community_path(community_record, locale:)` |
| 142 | F | `visit better_together.new_report_path( locale:,` |
| 178 | G | `visit better_together.render_page_path(page_record.slug, locale:)` |
| 207 | G | `visit better_together.render_page_path(page_record.slug, locale:)` |
| 236 | I | `visit better_together.report_path(report_record, locale:)` |

## `spec/docs_screenshots/better_together/content_security_review_states_spec.rb` (5)

| Line | Category | Call |
|---|---|---|
| 52 | H | `visit better_together.file_index_path(locale: I18n.default_locale)` |
| 86 | H | `visit better_together.file_index_path(locale: I18n.default_locale)` |
| 123 | H | `visit better_together.safety_cases_path(locale: I18n.default_locale)` |
| 154 | I | `visit better_together.conversation_path(conversation, person_id: user.person, locale: I18n.default_locale)` |
| 190 | I | `visit better_together.conversation_path(conversation, person_id: user.person, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/dark_mode_surfaces_spec.rb` (6)

| Line | Category | Call |
|---|---|---|
| 85 | I | `visit(better_together.seed_path(seed.id, locale:))` |
| 87 | I | `visit(better_together.conversation_path(conversation, locale:))` |
| 89 | G | `visit(better_together.render_page_path(path: iframe_page.slug, locale:))` |
| 92 | F | `visit better_together.edit_event_path(event, locale:)` |
| 97 | F | `visit better_together.edit_page_path(editor_page, locale:)` |
| 103 | F | `visit better_together.edit_platform_path(host_platform, locale:)` |

## `spec/docs_screenshots/better_together/event_attendees_block_filter_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 39 | I | `visit better_together.event_path(event, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/event_detail_order_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 58 | H | `visit better_together.events_path(locale: I18n.default_locale)` |
| 69 | I | `visit better_together.event_path(event, locale: I18n.default_locale)` |
| 78 | H | `visit better_together.events_path(locale: I18n.default_locale)` |
| 88 | I | `visit better_together.event_path(event, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/event_invitation_workflow_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 50 | I | `visit better_together.event_path( event,` |
| 87 | I | `visit better_together.event_path(event, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/event_location_picker_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 113 | F | `visit better_together.new_event_path(locale: I18n.default_locale)` |
| 170 | F | `visit better_together.edit_event_path(event, locale: I18n.default_locale)` |
| 217 | F | `visit better_together.new_event_path(locale: I18n.default_locale)` |
| 268 | F | `visit better_together.new_event_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/event_map_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 93 | I | `visit better_together.event_path(event, locale: I18n.default_locale)` |
| 140 | H | `visit better_together.events_path(locale: I18n.default_locale)` |
| 200 | H | `visit better_together.events_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/event_occurrences_ux_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 105 | H | `visit better_together.events_path(locale:)` |
| 156 | I | `visit better_together.event_path(recurring_event, locale:)` |
| 222 | I | `visit better_together.calendar_path(calendar, locale:)` |
| 270 | I | `visit better_together.calendar_path(calendar, locale:)` |

## `spec/docs_screenshots/better_together/event_series_spec.rb` (8)

| Line | Category | Call |
|---|---|---|
| 63 | H | `visit better_together.events_path(locale:)` |
| 72 | H | `visit better_together.events_path(locale:)` |
| 86 | I | `visit better_together.event_path(series, locale:)` |
| 95 | I | `visit better_together.event_path(series, locale:)` |
| 109 | I | `visit better_together.event_path(saturday, locale:)` |
| 117 | I | `visit better_together.event_path(saturday, locale:)` |
| 132 | I | `visit better_together.event_path(series, locale:)` |
| 143 | I | `visit better_together.event_path(series, locale:)` |

## `spec/docs_screenshots/better_together/event_show_map_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 44 | I | `visit better_together.event_path(event, locale:)` |

## `spec/docs_screenshots/better_together/events_form_status_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 78 | F | `visit better_together.edit_event_path(event, locale:)` |

## `spec/docs_screenshots/better_together/events_index_filter_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 112 | H | `visit better_together.events_path(locale:)` |
| 166 | H | `visit better_together.events_path(locale:, status: 'draft')` |
| 201 | H | `visit better_together.events_path(locale:)` |

## `spec/docs_screenshots/better_together/feature_access_grants_and_settings_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 64 | E | `visit platform_feature_access_grants_path(managed_platform, locale:)` |
| 103 | E | `visit edit_platform_feature_access_grant_path(managed_platform, grant, locale:)` |
| 135 | E | `visit better_together.personal_oauth_applications_path(locale:)` |

## `spec/docs_screenshots/better_together/federation_hub_spec.rb` (5)

| Line | Category | Call |
|---|---|---|
| 206 | I | `visit better_together.federation_hub_path(locale:)` |
| 246 | I | `visit better_together.federation_hub_path(locale:)` |
| 284 | I | `visit better_together.federation_hub_activity_path(locale:)` |
| 319 | F | `visit better_together.edit_post_path(federated_post, locale:)` |
| 370 | F | `visit better_together.edit_post_path(federated_post, locale:)` |

## `spec/docs_screenshots/better_together/file_download_block_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 66 | F | `visit better_together.edit_content_block_path(block, locale:)` |
| 73 | G | `visit better_together.render_page_path(path: 'board-documents', locale:)` |

## `spec/docs_screenshots/better_together/filter_option_visibility_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 50 | H | `visit better_together.posts_path(locale: I18n.default_locale)` |
| 68 | I | `visit better_together.calendar_path(calendar, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/framed_indexes_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 69 | H | `visit better_together.events_path(locale:, community_id: community.slug)` |
| 79 | H | `visit better_together.events_path(locale:, community_id: community.slug)` |
| 105 | H | `visit better_together.posts_path(locale:, community_id: community.slug)` |
| 115 | H | `visit better_together.posts_path(locale:, community_id: community.slug)` |

## `spec/docs_screenshots/better_together/geography_index_and_post_form_hooks_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 63 | H | `visit better_together.geography_regions_path(locale:)` |
| 73 | H | `visit better_together.geography_regions_path(locale:)` |
| 84 | F | `visit better_together.new_post_path(locale:)` |
| 95 | F | `visit better_together.new_post_path(locale:)` |

## `spec/docs_screenshots/better_together/header_menu_theme_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 56 | H | `visit better_together.settings_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/host_dashboard_managed_steward_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 59 | I | `visit managed_url(better_together.host_dashboard_path(locale: I18n.default_locale))` |

## `spec/docs_screenshots/better_together/host_dashboard_new_forms_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 49 | F | `visit better_together.new_platform_feature_access_grant_path(host_platform, locale:)` |
| 59 | F | `visit better_together.edit_platform_platform_domain_path(host_platform, custom_domain, locale:)` |
| 69 | F | `visit better_together.new_platform_connection_path(locale:)` |
| 79 | I | `visit better_together.platform_connection_path(connection, locale:)` |

## `spec/docs_screenshots/better_together/host_jobs_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 56 | H | `visit better_together.host_jobs_path(locale:)` |
| 77 | H | `visit better_together.host_jobs_path(locale:)` |

## `spec/docs_screenshots/better_together/image_block_link_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 49 | G | `visit better_together.render_page_path(path: page_record.slug, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/image_gallery_block_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 46 | G | `visit better_together.render_page_path(path: slug, locale:)` |

## `spec/docs_screenshots/better_together/image_gallery_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 33 | G | `visit better_together.render_page_path(path: page_record.slug, locale:, **gallery_params('grid', lightbox:))` |

## `spec/docs_screenshots/better_together/joatu_match_privacy_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 26 | F | `visit better_together.new_joatu_offer_path(locale:)` |
| 32 | F | `visit better_together.new_joatu_request_path(locale:)` |
| 47 | I | `visit better_together.joatu_offer_path(offer, locale:)` |
| 50 | H | `visit better_together.notifications_path(locale:)` |

## `spec/docs_screenshots/better_together/map_layer_attribution_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 63 | H | `visit better_together.communities_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/map_locate_feedback_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 61 | H | `visit better_together.communities_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/map_pin_styles_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 61 | H | `visit better_together.communities_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/markdown_block_dark_mode_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 54 | G | `visit better_together.render_page_path(path: page_record.slug, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/membership_lifecycle_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 68 | H | `visit platform_person_platform_memberships_path(host_platform, locale: I18n.default_locale)` |
| 90 | H | `visit platform_person_platform_memberships_path(host_platform, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/membership_request_workflow_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 50 | J | `visit '/en/users/sign-up'` |
| 62 | H | `visit better_together.community_membership_requests_path(community, locale: I18n.default_locale)` |
| 73 | I | `visit better_together.community_membership_request_path(community, open_request, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/membership_review_access_remediation_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 108 | H | `visit better_together.host_dashboard_membership_review_path(locale:)` |
| 138 | I | `visit better_together.community_path(review_community, locale:)` |

## `spec/docs_screenshots/better_together/mention_avatar_spacing_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 39 | I | `visit better_together.post_path(post_record, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/message_requests_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 38 | H | `visit better_together.message_requests_path(locale:)` |
| 50 | I | `visit better_together.message_request_path(message_request, locale:)` |

## `spec/docs_screenshots/better_together/new_platform_setup_wizard_spec.rb` (10)

| Line | Category | Call |
|---|---|---|
| 112 | D | `visit better_together.new_platform_setup_path(locale: I18n.default_locale)` |
| 121 | D | `visit better_together.new_platform_setup_path(locale: I18n.default_locale)` |
| 161 | H | `visit better_together.platforms_path(locale: I18n.default_locale)` |
| 209 | D | `visit better_together.new_platform_setup_path(locale: I18n.default_locale)` |
| 266 | D | `visit better_together.new_platform_setup_path(locale: I18n.default_locale)` |
| 316 | D | `visit better_together.new_platform_setup_path(locale: I18n.default_locale)` |
| 366 | D | `visit better_together.new_platform_setup_path(locale: I18n.default_locale)` |
| 411 | D | `visit better_together.new_platform_setup_path(locale: I18n.default_locale)` |
| 465 | D | `visit better_together.new_platform_setup_path(locale: I18n.default_locale)` |
| 521 | D | `visit better_together.new_platform_setup_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/page_feature_image_banner_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 47 | G | `visit better_together.render_page_path(path: record.slug, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/page_feature_image_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 53 | F | `visit better_together.edit_page_path(page_record.slug, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/page_seo_title_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 50 | F | `visit better_together.edit_page_path(page_record, locale: I18n.default_locale)` |
| 65 | F | `visit better_together.edit_page_path(page_record, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/pdf_reader_block_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 66 | J | `visit "/#{locale}/#{page_record.slug}"` |

## `spec/docs_screenshots/better_together/people_block_contributors_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 46 | J | `visit "/#{locale}/#{index.slug}"` |

## `spec/docs_screenshots/better_together/person_deletion_review_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 113 | F | `visit edit_user_registration_path(locale: I18n.default_locale)` |
| 142 | I | `visit settings_my_data_path(locale: I18n.default_locale)` |
| 168 | H | `visit person_seeds_path(locale: I18n.default_locale)` |
| 191 | I | `visit person_seed_path(seed_artifacts[:seed], locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/person_linked_seeds_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 48 | E | `visit better_together.person_linked_seeds_path(locale:)` |
| 57 | I | `visit better_together.person_linked_seed_path(linked_seed, locale:)` |

## `spec/docs_screenshots/better_together/person_links_and_access_grants_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 46 | H | `visit better_together.person_links_path(locale:)` |
| 56 | I | `visit better_together.person_link_path(person_link, locale:)` |
| 67 | H | `visit better_together.person_access_grants_path(locale:)` |
| 77 | I | `visit better_together.person_access_grant_path(access_grant, locale:)` |

## `spec/docs_screenshots/better_together/platform_content_slots_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 65 | F | `visit edit_platform_path(host_platform, locale:)` |
| 88 | J | `visit "/#{locale}/no-such-page-for-docs"` |

## `spec/docs_screenshots/better_together/platform_domains_admin_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 122 | H | `visit better_together.platform_platform_domains_path(host_platform, locale: I18n.default_locale)` |
| 188 | F | `visit better_together.new_platform_platform_domain_path(host_platform, locale: I18n.default_locale)` |
| 246 | F | `visit better_together.new_platform_platform_domain_path(host_platform, locale: I18n.default_locale)` |
| 284 | I | `visit better_together.platform_path(host_platform, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/platform_domains_steward_request_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 56 | C | `visit managed_url(better_together.new_user_session_path(locale: I18n.default_locale))` |
| 103 | F | `visit managed_url(better_together.new_platform_platform_domain_path(managed_platform, locale: I18n.default_locale))` |
| 136 | I | `visit managed_url(better_together.platform_platform_domains_path(managed_platform, locale: I18n.default_locale))` |

## `spec/docs_screenshots/better_together/platform_form_tabs_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 54 | F | `visit edit_platform_path(host_platform, locale:)` |

## `spec/docs_screenshots/better_together/platform_identity_providers_admin_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 78 | H | `visit better_together.platform_platform_identity_providers_path(host_platform, locale: I18n.default_locale)` |
| 118 | F | `visit better_together.new_platform_platform_identity_provider_path(host_platform, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/platform_integrations_tab_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 50 | F | `visit edit_platform_path(host_platform, locale:)` |

## `spec/docs_screenshots/better_together/platform_manager_least_privilege_review_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 82 | E | `visit better_together.users_path(locale:)` |
| 122 | F | `visit better_together.new_conversation_path(locale:)` |

## `spec/docs_screenshots/better_together/platform_quota_defaults_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 44 | F | `visit edit_platform_path(host_platform, locale:)` |
| 71 | F | `visit edit_platform_path(host_platform, locale:)` |

## `spec/docs_screenshots/better_together/platform_redirects_admin_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 48 | H | `visit platform_redirects_path(host_platform, locale:)` |
| 61 | F | `visit new_platform_redirect_path(host_platform, locale:)` |
| 74 | H | `visit import_platform_redirects_path(host_platform, locale:)` |

## `spec/docs_screenshots/better_together/platform_seed_export_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 41 | I | `visit platform_path(tenant, locale:)` |

## `spec/docs_screenshots/better_together/platform_snippets_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 60 | J | `visit(if page_name == 'index'` |

## `spec/docs_screenshots/better_together/platform_storage_tab_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 55 | F | `visit edit_platform_path(host_platform, locale:)` |
| 66 | H | `visit platform_storage_configurations_path(host_platform, locale:)` |

## `spec/docs_screenshots/better_together/platform_theme_settings_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 46 | F | `visit edit_platform_path(host_platform, locale:)` |
| 131 | I | `visit platform_path(host_platform, locale:)` |

## `spec/docs_screenshots/better_together/platform_trusted_domains_admin_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 68 | H | `visit better_together.platform_platform_trusted_domains_path(host_platform, locale: I18n.default_locale)` |
| 98 | F | `visit better_together.new_platform_platform_trusted_domain_path(host_platform, locale: I18n.default_locale)` |
| 118 | C | `visit better_together.new_user_registration_path(locale: I18n.default_locale, trusted_domain: 1)` |

## `spec/docs_screenshots/better_together/post_community_chip_spec.rb` (5)

| Line | Category | Call |
|---|---|---|
| 75 | H | `visit better_together.posts_path(locale: I18n.default_locale)` |
| 96 | I | `visit better_together.post_path(post_record, locale: I18n.default_locale)` |
| 108 | H | `visit better_together.posts_path(locale: I18n.default_locale)` |
| 120 | I | `visit better_together.post_path(post_record, locale: I18n.default_locale)` |
| 132 | I | `visit better_together.post_path(post_record, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/posts_index_ordering_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 49 | H | `visit better_together.posts_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/privacy_ceiling_notice_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 47 | F | `visit "/#{I18n.default_locale}/pages/#{host_page.slug}/edit"` |

## `spec/docs_screenshots/better_together/profile_section_tabs_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 50 | J | `visit path` |

## `spec/docs_screenshots/better_together/profile_visibility_conversation_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 55 | I | `visit better_together.conversation_path(conversation, locale:)` |
| 64 | I | `visit better_together.conversation_path(conversation, locale:)` |
| 74 | I | `visit better_together.person_path(partner, locale:)` |

## `spec/docs_screenshots/better_together/quota_llm_availability_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 37 | F | `visit edit_platform_path(host_platform, locale:)` |
| 65 | H | `visit better_together.platform_quota_grants_path(host_platform, locale:)` |

## `spec/docs_screenshots/better_together/recurrence_calendar_ux_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 40 | F | `visit better_together.new_event_path(locale:)` |
| 98 | I | `visit better_together.calendar_path(calendar, locale:)` |

## `spec/docs_screenshots/better_together/release_0_11_0_bot_safety_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 31 | C | `visit better_together.new_user_registration_path(locale: I18n.default_locale)` |
| 47 | C | `visit better_together.new_user_registration_path(locale: I18n.default_locale)` |
| 76 | H | `visit better_together.community_membership_requests_path(community, locale: I18n.default_locale)` |
| 92 | F | `visit better_together.new_report_path( locale: I18n.default_locale,` |

## `spec/docs_screenshots/better_together/release_0_11_0_content_block_roster_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 148 | F | `visit better_together.edit_page_path(chooser_page.slug, locale: I18n.default_locale)` |
| 290 | F | `visit better_together.edit_page_path(editor_page.slug, locale: I18n.default_locale)` |
| 348 | I | `visit better_together.page_path(render_page.slug, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/release_0_11_0_federation_platform_spec.rb` (6)

| Line | Category | Call |
|---|---|---|
| 220 | H | `visit better_together.platform_connections_path(locale: I18n.default_locale)` |
| 232 | F | `visit better_together.edit_platform_connection_path(platform_connection, locale: I18n.default_locale)` |
| 244 | I | `visit better_together.platform_path(host_platform, locale: I18n.default_locale)` |
| 261 | H | `visit better_together.person_platform_integrations_path(locale: I18n.default_locale)` |
| 273 | H | `visit better_together.platform_storage_configurations_path(host_platform, locale: I18n.default_locale)` |
| 285 | F | `visit better_together.new_platform_storage_configuration_path(host_platform, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/release_0_11_0_llm_robot_management_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 43 | I | `visit better_together.platform_path(host_platform, locale: I18n.default_locale)` |
| 78 | H | `visit better_together.platform_robots_path(host_platform, locale: I18n.default_locale)` |
| 103 | F | `visit better_together.edit_platform_robot_path(host_platform, translation_robot, locale: I18n.default_locale)` |
| 131 | I | `visit better_together.platform_path(host_platform, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/release_0_11_0_setup_wizard_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 39 | C | `visit new_user_session_path(locale: I18n.default_locale)` |
| 66 | D | `visit better_together.setup_wizard_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/release_0_11_0_uploads_gallery_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 97 | H | `visit better_together.file_index_path(locale: I18n.default_locale)` |
| 117 | F | `visit better_together.new_content_block_path( locale: I18n.default_locale,` |

## `spec/docs_screenshots/better_together/report_form_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 30 | J | `visit path` |

## `spec/docs_screenshots/better_together/review_operations_access_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 104 | I | `visit better_together.platform_path(host_platform, locale:)` |
| 166 | H | `visit better_together.host_dashboard_platform_connection_review_path(locale:)` |
| 190 | H | `visit better_together.host_dashboard_safety_review_path(locale:)` |

## `spec/docs_screenshots/better_together/rich_text_paragraph_spacing_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 42 | I | `visit better_together.post_path(post_record, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/robot_authored_page_post_publishing_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 52 | F | `visit better_together.edit_page_path(page_record, locale: I18n.default_locale)` |
| 63 | F | `visit better_together.edit_post_path(post_record, locale: I18n.default_locale)` |
| 74 | I | `visit better_together.page_path(page_record.slug, locale: I18n.default_locale)` |
| 85 | I | `visit better_together.post_path(post_record, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/safety_docs_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 87 | E | `visit better_together.new_report_path( locale: I18n.default_locale,` |
| 96 | E | `visit path` |

## `spec/docs_screenshots/better_together/seed_catalog_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 152 | H | `visit better_together.seed_catalog_seeds_path(locale: I18n.default_locale)` |
| 219 | H | `visit better_together.seed_catalog_seeds_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/settings_tab_embed_review_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 110 | H | `visit settings_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/settings_usage_tab_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 40 | H | `visit better_together.settings_path(locale:)` |

## `spec/docs_screenshots/better_together/settlement_page_tabs_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 53 | I | `visit better_together.geography_settlement_path(locale:, id: settlement.slug)` |
| 85 | H | `visit better_together.geography_settlements_path(locale:)` |
| 97 | H | `visit better_together.geography_settlements_path(locale:)` |

## `spec/docs_screenshots/better_together/settlement_weather_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 44 | J | `visit "/#{I18n.default_locale}/g/settlements/#{settlement.slug}"` |

## `spec/docs_screenshots/better_together/short_links_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 129 | H | `visit better_together.short_links_path(locale: I18n.default_locale)` |
| 152 | H | `visit better_together.short_links_path(locale: I18n.default_locale)` |
| 202 | I | `visit better_together.short_link_path(active_short_link, locale: I18n.default_locale)` |
| 247 | G | `visit better_together.render_page_path(page_record.slug, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/site_landmarks_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 60 | G | `visit better_together.render_page_path(path: static_page.slug, locale: I18n.default_locale)` |
| 76 | G | `visit better_together.render_page_path(path: static_page.slug, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/stacked_membership_roles_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 121 | I | `visit better_together.platform_path(host_platform, locale:)` |
| 152 | I | `visit better_together.community_path(review_community, locale:)` |

## `spec/docs_screenshots/better_together/static_pages_seed_content_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 118 | G | `visit better_together.render_page_path(slug, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/stimulus_attribute_forms_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 27 | F | `visit better_together.new_post_path(locale:)` |
| 47 | F | `visit better_together.new_navigation_area_navigation_item_path(area, locale:)` |

## `spec/docs_screenshots/better_together/theme_colour_modes_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 46 | H | `visit better_together.settings_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/trix_editor_dark_mode_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 41 | F | `visit better_together.new_post_path(locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/user_cookie_consent_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 59 | H | `visit better_together.settings_path(locale:)` |
| 88 | G | `visit better_together.render_page_path(page_record.slug, locale:)` |

## `spec/docs_screenshots/better_together/user_theme_preferences_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 46 | H | `visit settings_path(locale:)` |

## `spec/docs_screenshots/better_together/video_block_portrait_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 41 | I | `visit better_together.page_path(video_page.slug, locale: I18n.default_locale)` |

## `spec/docs_screenshots/better_together/weather_management_spec.rb` (5)

| Line | Category | Call |
|---|---|---|
| 84 | H | `visit better_together.host_dashboard_weather_path(locale:)` |
| 92 | H | `visit better_together.host_dashboard_weather_source_path(eccc, locale:)` |
| 100 | H | `visit better_together.confirm_host_dashboard_weather_feature_path(enabled: false, locale:)` |
| 108 | H | `visit better_together.confirm_host_dashboard_weather_source_path(eccc, enabled: false, locale:)` |
| 119 | H | `visit better_together.host_dashboard_weather_path(locale:)` |

## `spec/features/agreements/create_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 15 | H | `visit agreements_path(locale: I18n.default_locale)` |

## `spec/features/agreements/registration_consent_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 19 | C | `visit new_user_registration_path(locale: I18n.default_locale)` |
| 36 | C | `visit new_user_registration_path(locale: I18n.default_locale)` |

## `spec/features/better_together/account_deletion_accessibility_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 36 | E | `visit edit_user_registration_path(locale: I18n.default_locale)` |
| 44 | E | `visit edit_user_registration_path(locale: I18n.default_locale)` |
| 52 | F | `visit new_platform_deletion_request_path(locale: I18n.default_locale)` |
| 57 | F | `visit new_platform_deletion_request_path(locale: I18n.default_locale)` |

## `spec/features/better_together/comments_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 22 | I | `visit better_together.post_path(target_post, locale: I18n.default_locale)` |
| 40 | I | `visit better_together.post_path(target_post, locale: I18n.default_locale)` |
| 57 | I | `visit better_together.post_path(target_post, locale: I18n.default_locale)` |
| 71 | I | `visit better_together.post_path(target_post, locale: I18n.default_locale)` |

## `spec/features/better_together/consent_banner_accessibility_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 20 | C | `visit better_together.new_user_session_path(locale:)` |
| 32 | C | `visit better_together.new_user_session_path` |
| 46 | C | `visit better_together.new_user_session_path` |

## `spec/features/better_together/cookie_consent_settings_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 17 | H | `visit better_together.settings_path(locale: I18n.default_locale)` |
| 55 | H | `visit better_together.settings_path(locale: I18n.default_locale)` |

## `spec/features/better_together/csp_embed_accessibility_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 15 | F | `visit better_together.edit_platform_path(locale: I18n.default_locale, id: host_platform.slug)` |
| 19 | F | `visit better_together.edit_platform_path(locale: I18n.default_locale, id: host_platform.slug)` |
| 38 | G | `visit better_together.render_page_path(page_record.slug, locale: I18n.default_locale)` |

## `spec/features/better_together/dark_mode_readability_sweep_spec.rb` (7)

| Line | Category | Call |
|---|---|---|
| 66 | I | `visit better_together.seed_path(seed.id, locale:)` |
| 73 | I | `visit better_together.person_seed_path(seed, locale:)` |
| 81 | F | `visit better_together.edit_event_path(event, locale:)` |
| 94 | I | `visit better_together.conversation_path(conversation, locale:)` |
| 104 | G | `visit better_together.render_page_path(path: record.slug, locale:)` |
| 112 | F | `visit better_together.edit_page_path(record, locale:)` |
| 120 | F | `visit better_together.edit_platform_path(host_platform, locale:)` |

## `spec/features/better_together/device_permissions_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 13 | E | `visit settings_path(locale: I18n.default_locale)` |

## `spec/features/better_together/header_menu_layering_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 65 | H | `visit better_together.settings_path(locale: I18n.default_locale)` |

## `spec/features/better_together/host_jobs_spec.rb` (5)

| Line | Category | Call |
|---|---|---|
| 32 | H | `visit better_together.host_jobs_path(locale:)` |
| 43 | H | `visit better_together.host_jobs_path(locale:)` |
| 56 | H | `visit better_together.host_jobs_path(locale: :fr)` |
| 64 | H | `visit better_together.host_jobs_path(locale:)` |
| 78 | H | `visit better_together.host_jobs_path(locale:)` |

## `spec/features/better_together/image_gallery_accessibility_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 13 | G | `visit better_together.render_page_path(path: page_record.slug, locale: I18n.default_locale, **gallery_params(layout))` |

## `spec/features/better_together/image_gallery_lightbox_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 11 | G | `visit better_together.render_page_path(path: page_record.slug, locale: I18n.default_locale, **gallery_params('grid', lightbox: true))` |

## `spec/features/better_together/map_clustering_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 16 | H | `visit better_together.communities_path(locale:)` |

## `spec/features/better_together/map_geolocation_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 22 | H | `visit better_together.communities_path(locale:)` |

## `spec/features/better_together/map_layer_attribution_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 27 | H | `visit better_together.communities_path(locale:)` |

## `spec/features/better_together/mermaid_diagrams_spec.rb` (5)

| Line | Category | Call |
|---|---|---|
| 37 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 64 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 93 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 113 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 142 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |

## `spec/features/better_together/mermaid_toolbar_interactions_spec.rb` (12)

| Line | Category | Call |
|---|---|---|
| 46 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 59 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 71 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 82 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 98 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 110 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 129 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 139 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 157 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 175 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 207 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |
| 220 | G | `visit better_together.render_page_path(page_with_diagram.slug, locale: I18n.default_locale)` |

## `spec/features/better_together/metrics/rbac_user_experience_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 24 | F | `visit better_together.new_metrics_page_view_report_path(locale: I18n.default_locale)` |
| 43 | H | `visit better_together.metrics_link_click_reports_path(locale: I18n.default_locale)` |
| 49 | H | `visit better_together.metrics_link_checker_reports_path(locale: I18n.default_locale)` |

## `spec/features/better_together/metrics/reports_filters_spec.rb` (8)

| Line | Category | Call |
|---|---|---|
| 16 | J | `visit "/#{locale}/host/metrics/reports"` |
| 26 | J | `visit "/#{locale}/host/metrics/reports"` |
| 43 | J | `visit "/#{locale}/host/metrics/reports"` |
| 57 | J | `visit "/#{locale}/host/metrics/reports"` |
| 67 | J | `visit "/#{locale}/host/metrics/reports"` |
| 107 | J | `visit "/#{locale}/host/metrics/reports"` |
| 121 | J | `visit "/#{locale}/host/metrics/reports"` |
| 135 | J | `visit "/#{locale}/host/metrics/reports"` |

## `spec/features/better_together/multi_host_browser_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 11 | I | `visit multi_host_url('club.mds.localhost', "/#{I18n.default_locale}")` |
| 15 | I | `visit multi_host_url('guild.mds.localhost', "/#{I18n.default_locale}")` |

## `spec/features/better_together/new_platform_setup_wizard_accessibility_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 73 | D | `visit better_together.new_platform_setup_path(locale:)` |

## `spec/features/better_together/oauth_webhook_accessibility_spec.rb` (16)

| Line | Category | Call |
|---|---|---|
| 32 | H | `visit better_together.oauth_applications_path(locale: I18n.default_locale)` |
| 36 | H | `visit better_together.oauth_applications_path(locale: I18n.default_locale)` |
| 45 | I | `visit better_together.oauth_application_path(oauth_application, locale: I18n.default_locale)` |
| 49 | I | `visit better_together.oauth_application_path(oauth_application, locale: I18n.default_locale)` |
| 58 | F | `visit better_together.new_oauth_application_path(locale: I18n.default_locale)` |
| 62 | F | `visit better_together.new_oauth_application_path(locale: I18n.default_locale)` |
| 71 | F | `visit better_together.edit_oauth_application_path(oauth_application, locale: I18n.default_locale)` |
| 75 | F | `visit better_together.edit_oauth_application_path(oauth_application, locale: I18n.default_locale)` |
| 91 | H | `visit better_together.webhook_endpoints_path(locale: I18n.default_locale)` |
| 95 | H | `visit better_together.webhook_endpoints_path(locale: I18n.default_locale)` |
| 104 | I | `visit better_together.webhook_endpoint_path(webhook_endpoint, locale: I18n.default_locale)` |
| 108 | I | `visit better_together.webhook_endpoint_path(webhook_endpoint, locale: I18n.default_locale)` |
| 117 | F | `visit better_together.new_webhook_endpoint_path(locale: I18n.default_locale)` |
| 121 | F | `visit better_together.new_webhook_endpoint_path(locale: I18n.default_locale)` |
| 130 | F | `visit better_together.edit_webhook_endpoint_path(webhook_endpoint, locale: I18n.default_locale)` |
| 134 | F | `visit better_together.edit_webhook_endpoint_path(webhook_endpoint, locale: I18n.default_locale)` |

## `spec/features/better_together/page_feedback_bar_accessibility_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 30 | G | `visit better_together.render_page_path(page_record.slug, locale:)` |

## `spec/features/better_together/person_identity_in_conversations_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 21 | E | `visit better_together.conversation_path(conversation, locale:)` |
| 26 | E | `visit better_together.person_path(partner, locale:)` |
| 32 | I | `visit better_together.conversation_path(conversation, locale:)` |
| 45 | F | `visit better_together.edit_person_path(viewer.person, locale:)` |

## `spec/features/better_together/platform_snippets_accessibility_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 35 | F | `visit better_together.edit_platform_path(host_platform, locale:)` |

## `spec/features/better_together/platform_theme_accessibility_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 11 | F | `visit better_together.edit_platform_path(locale: I18n.default_locale, id: host_platform.slug)` |

## `spec/features/better_together/reports_accessibility_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 47 | F | `visit better_together.new_report_path( locale:,` |

## `spec/features/better_together/secret_toggle_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 21 | I | `visit better_together.oauth_application_path(oauth_application, locale: I18n.default_locale)` |
| 26 | I | `visit better_together.oauth_application_path(oauth_application, locale: I18n.default_locale)` |
| 83 | I | `visit better_together.webhook_endpoint_path(webhook_endpoint, locale: I18n.default_locale)` |
| 88 | I | `visit better_together.webhook_endpoint_path(webhook_endpoint, locale: I18n.default_locale)` |

## `spec/features/better_together/settings_cookie_pane_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 13 | H | `visit better_together.settings_path(locale: I18n.default_locale)` |

## `spec/features/better_together/settings_tab_panes_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 11 | H | `visit better_together.settings_path(locale: I18n.default_locale) }` |

## `spec/features/better_together/settlement_weather_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 14 | J | `visit "/#{I18n.default_locale}/g/settlements/#{settlement.slug}"` |
| 27 | J | `visit "/#{I18n.default_locale}/g/settlements/#{settlement.slug}"` |
| 41 | J | `visit "/#{I18n.default_locale}/g/settlements/#{settlement.slug}"` |

## `spec/features/better_together/share_buttons_spec.rb` (13)

| Line | Category | Call |
|---|---|---|
| 20 | G | `visit better_together.render_page_path(published_page.slug, locale: I18n.default_locale)` |
| 31 | G | `visit better_together.render_page_path(published_page.slug, locale: I18n.default_locale)` |
| 40 | G | `visit better_together.render_page_path(published_page.slug, locale: I18n.default_locale)` |
| 49 | G | `visit better_together.render_page_path(published_page.slug, locale: I18n.default_locale)` |
| 64 | G | `visit better_together.render_page_path(published_page.slug, locale: I18n.default_locale)` |
| 77 | G | `visit better_together.render_page_path(published_page.slug, locale: I18n.default_locale)` |
| 88 | G | `visit better_together.render_page_path(published_page.slug, locale: I18n.default_locale)` |
| 101 | G | `visit better_together.render_page_path(published_page.slug, locale: I18n.default_locale)` |
| 121 | I | `visit better_together.page_path(private_page, locale: I18n.default_locale)` |
| 136 | I | `visit better_together.post_path(published_post, locale: I18n.default_locale)` |
| 148 | I | `visit better_together.post_path(published_post, locale: I18n.default_locale)` |
| 167 | G | `visit better_together.render_page_path(published_page.slug, locale: I18n.default_locale)` |
| 215 | G | `visit better_together.render_page_path(published_page.slug, locale: I18n.default_locale)` |

## `spec/features/better_together/shared_map_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 19 | H | `visit better_together.communities_path(locale:)` |
| 59 | I | `visit better_together.map_path(geography_map, locale:)` |
| 76 | H | `visit better_together.communities_path(locale:)` |

## `spec/features/better_together/short_links/clipboard_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 36 | I | `visit better_together.short_link_path(short_link, locale: I18n.default_locale)` |
| 80 | H | `visit better_together.short_links_path(locale: I18n.default_locale)` |
| 132 | G | `visit better_together.render_page_path(published_page.slug, locale: I18n.default_locale)` |

## `spec/features/better_together/sidebar_nav_cache_invalidation_spec.rb` (13)

| Line | Category | Call |
|---|---|---|
| 56 | I | `visit better_together.page_path(current_page, locale: I18n.default_locale)` |
| 66 | I | `visit better_together.page_path(current_page, locale: I18n.default_locale)` |
| 87 | I | `visit better_together.page_path(current_page, locale: I18n.default_locale)` |
| 98 | I | `visit better_together.page_path(current_page, locale: I18n.default_locale)` |
| 117 | I | `visit better_together.page_path(current_page, locale: I18n.default_locale)` |
| 125 | I | `visit better_together.page_path(current_page, locale: I18n.default_locale)` |
| 135 | I | `visit better_together.page_path(current_page, locale: I18n.default_locale)` |
| 144 | I | `visit better_together.page_path(current_page, locale: I18n.default_locale)` |
| 156 | I | `visit better_together.page_path(current_page, locale: I18n.default_locale)` |
| 172 | I | `visit better_together.page_path(current_page, locale: I18n.default_locale)` |
| 177 | I | `visit better_together.page_path(other_page, locale: I18n.default_locale)` |
| 185 | I | `visit better_together.page_path(current_page, locale: I18n.default_locale)` |
| 189 | I | `visit better_together.page_path(other_page, locale: I18n.default_locale)` |

## `spec/features/better_together/site_accessibility_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 27 | E | `visit better_together.render_page_path(path: static_page.slug, locale: I18n.default_locale)` |
| 34 | C | `visit new_user_session_path(locale: I18n.default_locale)` |
| 43 | G | `visit better_together.render_page_path(path: static_page.slug, locale: I18n.default_locale)` |

## `spec/features/better_together/tabs_navigation_spec.rb` (16)

| Line | Category | Call |
|---|---|---|
| 126 | E | `visit better_together.resource_permissions_path(locale:)` |
| 138 | E | `visit better_together.resource_permissions_path(locale:)` |
| 151 | E | `visit "#{better_together.resource_permissions_path(locale:)}##{community_action_tab_id}"` |
| 162 | E | `visit "#{better_together.resource_permissions_path(locale:)}##{platform_action_tab_id}"` |
| 169 | E | `visit better_together.resource_permissions_path(locale:)` |
| 182 | E | `visit better_together.resource_permissions_path(locale:)` |
| 195 | E | `visit better_together.resource_permissions_path(locale:)` |
| 211 | E | `visit better_together.resource_permissions_path(locale:)` |
| 220 | H | `visit better_together.resource_permissions_path(locale:)` |
| 226 | H | `visit better_together.roles_path(locale:)` |
| 238 | H | `visit better_together.events_path(locale:)` |
| 241 | I | `visit better_together.joatu_hub_path(locale:)` |
| 244 | E | `visit "/#{locale}/about"` |
| 250 | E | `visit better_together.resource_permissions_path(locale:)` |
| 275 | J | `visit path` |
| 294 | H | `visit better_together.metrics_reports_path(locale:)` |

## `spec/features/better_together/theme_contrast_sweep_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 153 | H | `visit better_together.settings_path(locale: I18n.default_locale)` |
| 173 | H | `visit better_together.settings_path(locale: I18n.default_locale)` |

## `spec/features/better_together/timezone_selector_accessibility_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 22 | F | `visit better_together.edit_event_path(test_event, locale: I18n.default_locale)` |
| 25 | F | `visit better_together.edit_event_path(test_event, locale: I18n.default_locale)` |
| 162 | H | `visit better_together.communities_path(locale: I18n.default_locale)` |

## `spec/features/better_together/uploads_accessibility_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 61 | H | `visit file_index_path(locale: I18n.default_locale)` |
| 78 | F | `visit new_content_block_path(locale: I18n.default_locale, block_type: 'BetterTogether::Content::Image')` |
| 92 | F | `visit new_content_block_path(locale: I18n.default_locale, block_type: 'BetterTogether::Content::Image')` |

## `spec/features/better_together/user_theme_live_apply_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 54 | H | `visit better_together.settings_path(locale: I18n.default_locale)` |

## `spec/features/better_together/weather_management_accessibility_spec.rb` (5)

| Line | Category | Call |
|---|---|---|
| 21 | H | `visit better_together.host_dashboard_weather_path(locale:)` |
| 28 | H | `visit better_together.host_dashboard_weather_source_path(source, locale:)` |
| 38 | H | `visit better_together.host_dashboard_weather_path(locale:)` |
| 42 | H | `visit better_together.host_dashboard_weather_source_path(source, locale:)` |
| 50 | H | `visit better_together.host_dashboard_weather_path(locale:)` |

## `spec/features/checklist_create_appends_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 38 | I | `visit better_together.checklist_path(checklist, locale: I18n.default_locale)` |
| 74 | I | `visit current_path` |

## `spec/features/checklist_person_completion_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 29 | I | `visit better_together.checklist_path(checklist, locale: I18n.default_locale)` |

## `spec/features/checklist_reorder_system_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 28 | I | `visit better_together.checklist_path(checklist, locale: I18n.default_locale)` |

## `spec/features/content/pdf_reader_block_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 34 | J | `visit "/#{I18n.default_locale}/#{page_record.slug}"` |

## `spec/features/conversations/create_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 70 | F | `visit new_conversation_path(locale: I18n.default_locale)` |

## `spec/features/conversations/send_message_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 49 | H | `visit conversations_path(locale: I18n.default_locale)` |

## `spec/features/conversations_client_validation_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 19 | F | `visit better_together.new_conversation_path(locale: I18n.default_locale, conversation: { participant_ids: [other_person.id] })` |

## `spec/features/devise/registration_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 47 | C | `visit better_together.new_user_registration_path` |

## `spec/features/events/edit_preserve_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 31 | F | `visit better_together.edit_event_path(event, locale: I18n.locale)` |

## `spec/features/events/event_location_picker_accessibility_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 33 | F | `visit better_together.new_event_path(locale:)` |
| 37 | F | `visit better_together.new_event_path(locale:)` |

## `spec/features/events/event_occurrences_ux_spec.rb` (7)

| Line | Category | Call |
|---|---|---|
| 46 | H | `visit better_together.events_path(locale:)` |
| 53 | H | `visit better_together.events_path(locale:)` |
| 66 | I | `visit better_together.calendar_path(calendar, locale:, start_date: month_start.to_date.iso8601)` |
| 79 | I | `visit better_together.calendar_path(calendar, locale:, start_date: future_month_start.iso8601)` |
| 89 | I | `visit better_together.calendar_path(calendar, locale:, start_date: future_date.beginning_of_month.iso8601)` |
| 104 | I | `visit better_together.calendar_path(calendar, locale:, start_date: moved_date.to_date.beginning_of_month.iso8601)` |
| 113 | I | `visit better_together.calendar_path(calendar, locale:, start_date: occurrence_date.beginning_of_month.iso8601)` |

## `spec/features/events/location_selector_spec.rb` (7)

| Line | Category | Call |
|---|---|---|
| 12 | I | `visit better_together.destroy_user_session_path(locale: I18n.default_locale)` |
| 86 | F | `visit better_together.new_event_path(locale: I18n.default_locale)` |
| 109 | F | `visit better_together.new_event_path(locale: I18n.default_locale)` |
| 135 | F | `visit better_together.new_event_path(locale: I18n.default_locale)` |
| 158 | F | `visit better_together.new_event_path(locale: I18n.default_locale)` |
| 177 | F | `visit better_together.new_event_path(locale: I18n.default_locale)` |
| 206 | F | `visit better_together.new_event_path(locale: I18n.default_locale)` |

## `spec/features/events/publishing_agreement_gate_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 25 | F | `visit better_together.new_event_path(locale: I18n.default_locale)` |
| 36 | F | `visit better_together.new_event_path(locale: I18n.default_locale)` |

## `spec/features/events/recurrence_form_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 13 | I | `visit better_together.destroy_user_session_path(locale: locale)` |
| 27 | F | `visit better_together.new_event_path(locale: locale)` |

## `spec/features/events/timezone_datetime_form_spec.rb` (5)

| Line | Category | Call |
|---|---|---|
| 41 | I | `visit better_together.destroy_user_session_path(locale: locale)` |
| 53 | F | `visit better_together.new_event_path(locale: locale)` |
| 115 | F | `visit better_together.edit_event_path(event, locale: locale)` |
| 160 | F | `visit better_together.edit_event_path(event, locale: locale)` |
| 184 | F | `visit better_together.edit_event_path(event, locale: locale)` |

## `spec/features/facebook_oauth_integration_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 41 | J | `visit '/users/auth/facebook/callback'` |
| 55 | J | `visit '/users/auth/facebook/callback' }.not_to change(BetterTogether::PersonPlatformIntegration, :count)` |
| 64 | J | `visit '/users/auth/facebook/callback' }.not_to change(BetterTogether.user_class, :count)` |
| 73 | J | `visit '/users/auth/facebook/callback' }.not_to change(BetterTogether.user_class, :count)` |

## `spec/features/github_oauth_integration_spec.rb` (12)

| Line | Category | Call |
|---|---|---|
| 41 | J | `visit '/users/auth/github/callback'` |
| 81 | J | `visit '/users/auth/github/callback'` |
| 125 | J | `visit '/users/auth/github/callback'` |
| 146 | J | `visit '/users/auth/github/callback'` |
| 176 | J | `visit '/users/auth/github/callback'` |
| 195 | J | `visit '/users/auth/github/callback'` |
| 210 | J | `visit '/users/auth/github/callback'` |
| 248 | J | `visit '/users/auth/github/callback'` |
| 262 | J | `visit '/users/auth/github/callback'` |
| 304 | J | `visit '/users/auth/github/callback'` |
| 316 | J | `visit '/users/auth/github/callback'` |
| 321 | J | `visit '/'` |

## `spec/features/google_oauth_integration_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 33 | J | `visit '/users/auth/google_oauth2/callback'` |
| 47 | J | `visit '/users/auth/google_oauth2/callback'` |
| 57 | J | `visit '/users/auth/google_oauth2/callback' }.not_to change(BetterTogether.user_class, :count)` |

## `spec/features/invitations/platform_invitation_create_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 21 | H | `visit better_together.platform_platform_invitations_path(host_platform, locale: I18n.locale)` |
| 39 | H | `visit better_together.platform_platform_invitations_path(host_platform, locale: I18n.locale)` |

## `spec/features/joatu/offers_requests_forms_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 21 | F | `visit new_joatu_offer_path(locale: I18n.default_locale)` |
| 36 | F | `visit new_joatu_request_path(locale: I18n.default_locale)` |

## `spec/features/joatu/respond_with_offer_hidden_when_response_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 18 | I | `visit better_together.joatu_request_path(@request, locale: I18n.locale) # rubocop:todo RSpec/InstanceVariable` |

## `spec/features/joatu/respond_with_offer_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 17 | I | `visit better_together.joatu_request_path(request_resource, locale: I18n.locale)` |

## `spec/features/joatu/respond_with_request_hidden_when_response_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 25 | I | `visit better_together.joatu_offer_path(@offer, locale: I18n.locale) # rubocop:todo RSpec/InstanceVariable` |

## `spec/features/notifications/email_preferences_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 13 | F | `visit edit_person_path(id: 'me', locale: I18n.default_locale)` |
| 18 | F | `visit edit_person_path(id: 'me', locale: I18n.default_locale)` |
| 22 | F | `visit edit_person_path(id: 'me', locale: I18n.default_locale)` |

## `spec/features/notifications/mark_as_read_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 26 | I | `visit conversation_path(id: conversation, person_id: user.person, locale: I18n.default_locale)` |

## `spec/features/notifications/unread_badge_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 8 | H | `visit conversations_path(locale: I18n.default_locale)` |

## `spec/features/openid_connect_integration_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 39 | J | `visit '/users/auth/openid_connect/callback' }.not_to change(BetterTogether.user_class, :count)` |
| 45 | J | `visit '/users/auth/openid_connect/callback'` |
| 55 | J | `visit '/users/auth/openid_connect/callback'` |
| 66 | J | `visit '/users/auth/openid_connect/callback'` |

## `spec/features/setup_wizard_spec.rb` (2)

| Line | Category | Call |
|---|---|---|
| 15 | E | `visit '/'` |
| 18 | C | `visit better_together.new_user_session_path(locale: I18n.locale)` |

## `spec/features/stimulus/data_attributes_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 20 | F | `visit better_together.new_post_path(locale:)` |
| 31 | F | `visit better_together.new_navigation_area_navigation_item_path(area, locale:)` |
| 41 | F | `visit better_together.new_post_path(locale:)` |

## `spec/features/uploads/gallery_spec.rb` (6)

| Line | Category | Call |
|---|---|---|
| 66 | H | `visit file_index_path(locale: I18n.default_locale)` |
| 100 | H | `visit file_index_path(locale: I18n.default_locale)` |
| 130 | H | `visit file_index_path(locale: I18n.default_locale)` |
| 137 | F | `visit new_content_block_path(locale: I18n.default_locale, block_type: 'BetterTogether::Content::Image')` |
| 157 | F | `visit new_content_block_path(locale: I18n.default_locale, block_type: 'BetterTogether::Content::Image')` |
| 177 | F | `visit new_content_block_path(locale: I18n.default_locale, block_type: 'BetterTogether::Content::Image')` |

## `spec/support/automatic_test_configuration.rb` (1)

| Line | Category | Call |
|---|---|---|
| 515 | A | `visit new_conversation_path(locale: I18n.default_locale)` |

## `spec/support/better_together/address_geography_helpers.rb` (1)

| Line | Category | Call |
|---|---|---|
| 9 | A | `visit better_together.new_event_path(locale: I18n.default_locale)` |

## `spec/support/better_together/capybara_feature_helpers.rb` (2)

| Line | Category | Call |
|---|---|---|
| 103 | A | `visit new_user_session_path(locale: I18n.default_locale)` |
| 198 | A | `visit new_user_registration_path(invitation_code: token, locale: I18n.default_locale)` |

## `spec/support/better_together/conversation_helpers.rb` (1)

| Line | Category | Call |
|---|---|---|
| 24 | A | `visit new_conversation_path(locale: I18n.default_locale)` |

## `spec/support/better_together/devise_session_helpers.rb` (2)

| Line | Category | Call |
|---|---|---|
| 94 | A | `visit new_user_session_path(locale: I18n.default_locale)` |
| 135 | A | `visit new_user_registration_path(invitation_code: token, locale: I18n.default_locale)` |

## `spec/support/better_together/managed_platform_browser_helpers.rb` (1)

| Line | Category | Call |
|---|---|---|
| 48 | A | `visit managed_url(better_together.new_user_session_path(locale: I18n.default_locale))` |

## `spec/support/helpers/invitation_test_helpers.rb` (1)

| Line | Category | Call |
|---|---|---|
| 98 | A | `visit current_path` |

## `spec/system/better_together/content/css_block_crud_spec.rb` (4)

| Line | Category | Call |
|---|---|---|
| 30 | F | `visit better_together.new_content_block_path( locale: I18n.default_locale,` |
| 52 | F | `visit better_together.edit_content_block_path( locale: I18n.default_locale,` |
| 72 | F | `visit better_together.edit_content_block_path( locale: I18n.default_locale,` |
| 92 | I | `visit better_together.content_block_path( locale: I18n.default_locale,` |

## `spec/system/better_together/declined_invitation_resend_spec.rb` (1)

| Line | Category | Call |
|---|---|---|
| 28 | I | `visit better_together.community_path(locale: I18n.default_locale, id: community.slug)` |

## `spec/system/better_together/metrics/filter_controllers_spec.rb` (6)

| Line | Category | Call |
|---|---|---|
| 19 | J | `visit "/#{locale}/host/metrics/reports"` |
| 32 | J | `visit "/#{locale}/host/metrics/reports"` |
| 46 | J | `visit "/#{locale}/host/metrics/reports"` |
| 57 | J | `visit "/#{locale}/host/metrics/reports"` |
| 83 | J | `visit "/#{locale}/host/metrics/reports"` |
| 98 | J | `visit "/#{locale}/host/metrics/reports"` |

## `spec/system/invitation_resend_ui_spec.rb` (3)

| Line | Category | Call |
|---|---|---|
| 29 | I | `visit better_together.community_path(locale: I18n.default_locale, id: community.slug)` |
| 51 | I | `visit better_together.community_path(locale: I18n.default_locale, id: community.slug)` |
| 87 | I | `visit better_together.community_path(locale: I18n.default_locale, id: community.slug)` |
