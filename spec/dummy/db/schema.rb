# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.2].define(version: 2026_12_24_145658) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_trgm"
  enable_extension "pgcrypto"
  enable_extension "postgis"

  create_table "action_mailbox_inbound_emails", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "status", default: 0, null: false
    t.string "message_id", null: false
    t.string "message_checksum", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["message_id", "message_checksum"], name: "index_action_mailbox_inbound_emails_uniqueness", unique: true
  end

  create_table "action_text_rich_texts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.text "body"
    t.string "record_type", null: false
    t.uuid "record_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "locale"
    t.index ["record_type", "record_id", "name", "locale"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.uuid "record_id", null: false
    t.uuid "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "locale", default: "en", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id", "locale"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "better_together_activities", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "trackable_type"
    t.uuid "trackable_id"
    t.string "owner_type"
    t.uuid "owner_id"
    t.string "key"
    t.jsonb "parameters", default: "{}"
    t.string "recipient_type"
    t.uuid "recipient_id"
    t.string "privacy", limit: 50, default: "private", null: false
    t.uuid "platform_id"
    t.index ["owner_type", "owner_id"], name: "bt_activities_by_owner"
    t.index ["platform_id"], name: "index_better_together_activities_on_platform_id"
    t.index ["privacy"], name: "by_better_together_activities_privacy"
    t.index ["recipient_type", "recipient_id"], name: "bt_activities_by_recipient"
    t.index ["trackable_type", "trackable_id"], name: "bt_activities_by_trackable"
  end

  create_table "better_together_addresses", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "label", default: "main", null: false
    t.boolean "physical", default: true, null: false
    t.boolean "postal", default: false, null: false
    t.string "line1"
    t.string "line2"
    t.string "city_name"
    t.string "state_province_name"
    t.string "postal_code"
    t.string "country_name"
    t.string "privacy", limit: 50, default: "private", null: false
    t.uuid "contact_detail_id"
    t.boolean "primary_flag", default: false, null: false
    t.uuid "platform_id"
    t.uuid "country_id"
    t.uuid "state_id"
    t.uuid "settlement_id"
    t.index ["contact_detail_id", "primary_flag"], name: "index_bt_addresses_on_contact_detail_id_and_primary", unique: true, where: "(primary_flag IS TRUE)"
    t.index ["contact_detail_id"], name: "index_better_together_addresses_on_contact_detail_id"
    t.index ["country_id"], name: "index_bt_addresses_on_country_id"
    t.index ["platform_id"], name: "index_better_together_addresses_on_platform_id"
    t.index ["privacy"], name: "by_better_together_addresses_privacy"
    t.index ["settlement_id"], name: "index_bt_addresses_on_settlement_id"
    t.index ["state_id"], name: "index_bt_addresses_on_state_id"
  end

  create_table "better_together_agent_grants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "robot_id", null: false
    t.uuid "platform_id", null: false
    t.uuid "operator_id", null: false
    t.uuid "community_id"
    t.uuid "granted_by_id"
    t.string "scopes", default: [], null: false, array: true
    t.datetime "expires_at"
    t.datetime "revoked_at"
    t.index "robot_id, platform_id, COALESCE(community_id, '00000000-0000-0000-0000-000000000000'::uuid)", name: "idx_bt_agent_grants_one_open", unique: true, where: "(revoked_at IS NULL)"
    t.index ["community_id"], name: "idx_bt_agent_grants_community"
    t.index ["granted_by_id"], name: "idx_bt_agent_grants_granted_by"
    t.index ["operator_id"], name: "idx_bt_agent_grants_operator"
    t.index ["platform_id"], name: "idx_bt_agent_grants_platform"
    t.index ["robot_id"], name: "idx_bt_agent_grants_robot"
  end

  create_table "better_together_agreement_participants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "agreement_id", null: false
    t.uuid "person_id"
    t.string "group_identifier"
    t.datetime "accepted_at"
    t.string "acceptance_method", default: "agreement_review", null: false
    t.string "agreement_identifier_snapshot", null: false
    t.string "agreement_title_snapshot", null: false
    t.datetime "agreement_updated_at_snapshot", null: false
    t.string "agreement_content_digest", null: false
    t.jsonb "audit_context", default: {}, null: false
    t.string "participant_type", null: false
    t.uuid "participant_id", null: false
    t.uuid "platform_id"
    t.index ["agreement_id", "participant_type", "participant_id"], name: "idx_better_together_agreement_participants_unique_participant", unique: true
    t.index ["agreement_id", "person_id"], name: "index_bt_agreement_participants_on_agreement_and_person", unique: true
    t.index ["agreement_id"], name: "index_better_together_agreement_participants_on_agreement_id"
    t.index ["group_identifier"], name: "idx_on_group_identifier_06b6e57c0b"
    t.index ["person_id"], name: "index_better_together_agreement_participants_on_person_id"
    t.index ["platform_id"], name: "index_better_together_agreement_participants_on_platform_id"
  end

  create_table "better_together_agreement_terms", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.integer "position", null: false
    t.boolean "protected", default: false, null: false
    t.uuid "agreement_id", null: false
    t.uuid "platform_id"
    t.index ["agreement_id"], name: "index_better_together_agreement_terms_on_agreement_id"
    t.index ["platform_id", "agreement_id", "identifier"], name: "idx_bt_agreement_terms_on_platform_parent_identifier", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_agreement_terms_on_platform_id"
  end

  create_table "better_together_agreements", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "creator_id"
    t.string "identifier", limit: 100, null: false
    t.boolean "protected", default: false, null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.boolean "collective", default: false, null: false
    t.uuid "page_id"
    t.string "agreement_kind", default: "policy_consent", null: false
    t.string "required_for", default: "none", null: false
    t.boolean "active_for_consent", default: true, null: false
    t.string "lifecycle_state", default: "active", null: false
    t.boolean "requires_reacceptance", default: false, null: false
    t.text "change_summary"
    t.uuid "platform_id"
    t.index ["creator_id"], name: "by_better_together_agreements_creator"
    t.index ["identifier", "platform_id"], name: "idx_bt_agreements_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["lifecycle_state"], name: "index_better_together_agreements_on_lifecycle_state"
    t.index ["page_id"], name: "index_better_together_agreements_on_page_id"
    t.index ["platform_id"], name: "index_better_together_agreements_on_platform_id"
    t.index ["privacy"], name: "by_better_together_agreements_privacy"
  end

  create_table "better_together_ai_log_translations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "request", null: false
    t.text "response"
    t.string "model", null: false
    t.integer "prompt_tokens", default: 0, null: false
    t.integer "completion_tokens", default: 0, null: false
    t.integer "tokens_used", default: 0, null: false
    t.decimal "estimated_cost", precision: 10, scale: 5, default: "0.0", null: false
    t.datetime "start_time"
    t.datetime "end_time"
    t.string "status", default: "pending", null: false
    t.uuid "initiator_id"
    t.string "source_locale", null: false
    t.string "target_locale", null: false
    t.uuid "platform_id"
    t.index ["initiator_id"], name: "index_better_together_ai_log_translations_on_initiator_id"
    t.index ["model"], name: "index_better_together_ai_log_translations_on_model"
    t.index ["platform_id"], name: "index_better_together_ai_log_translations_on_platform_id"
    t.index ["source_locale"], name: "index_better_together_ai_log_translations_on_source_locale"
    t.index ["status"], name: "index_better_together_ai_log_translations_on_status"
    t.index ["target_locale"], name: "index_better_together_ai_log_translations_on_target_locale"
  end

  create_table "better_together_authorships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "position", null: false
    t.string "authorable_type", null: false
    t.uuid "authorable_id", null: false
    t.uuid "author_id", null: false
    t.uuid "creator_id"
    t.string "author_type", null: false
    t.string "role", default: "author", null: false
    t.string "contribution_type", default: "content", null: false
    t.jsonb "details", default: {}, null: false
    t.uuid "platform_id"
    t.index ["author_type", "author_id"], name: "by_authorship_author_type_and_id"
    t.index ["authorable_type", "authorable_id", "role"], name: "by_better_together_authorships_authorable_role"
    t.index ["authorable_type", "authorable_id"], name: "by_authorship_authorable"
    t.index ["contribution_type"], name: "by_better_together_authorships_contribution_type"
    t.index ["creator_id"], name: "by_better_together_authorships_creator"
    t.index ["platform_id"], name: "index_better_together_authorships_on_platform_id"
    t.index ["role"], name: "by_better_together_authorships_role"
  end

  create_table "better_together_billing_agreement_requirements", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "agreement_id", null: false
    t.string "target_type"
    t.uuid "target_id"
    t.string "purpose"
    t.string "payment_method"
    t.string "mode", default: "additional", null: false
    t.integer "position", default: 0, null: false
    t.index ["agreement_id"], name: "idx_bt_billing_agr_req_agreement"
    t.index ["platform_id"], name: "idx_bt_billing_agr_req_platform"
    t.index ["target_type", "target_id"], name: "idx_bt_billing_agr_req_target"
  end

  create_table "better_together_billing_credit_accounts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "holder_id"
    t.string "currency", null: false
    t.bigint "balance_cents", default: 0, null: false
    t.index ["holder_id"], name: "idx_bt_billing_credit_accounts_holder"
    t.index ["id", "platform_id"], name: "idx_bt_billing_credit_accounts_id_platform", unique: true
    t.index ["platform_id", "holder_id", "currency"], name: "idx_bt_billing_credit_accounts_holder_currency", unique: true
    t.index ["platform_id"], name: "idx_bt_billing_credit_accounts_platform"
    t.check_constraint "balance_cents >= 0", name: "chk_bt_billing_credit_accounts_balance"
  end

  create_table "better_together_billing_credit_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "credit_account_id", null: false
    t.uuid "credit_lot_id", null: false
    t.uuid "reverses_entry_id"
    t.uuid "actor_id"
    t.string "kind", null: false
    t.string "transaction_key", null: false
    t.bigint "amount_cents", null: false
    t.bigint "balance_after_cents", null: false
    t.string "source_type"
    t.uuid "source_id"
    t.string "note"
    t.index ["actor_id"], name: "idx_bt_billing_credit_entries_actor"
    t.index ["credit_account_id", "created_at"], name: "idx_bt_billing_credit_entries_account_time"
    t.index ["credit_lot_id"], name: "idx_bt_billing_credit_entries_lot"
    t.index ["id", "platform_id"], name: "idx_bt_billing_credit_entries_id_platform", unique: true
    t.index ["platform_id", "transaction_key", "credit_lot_id"], name: "idx_bt_billing_credit_entries_transaction", unique: true
    t.index ["platform_id"], name: "idx_bt_billing_credit_entries_platform"
    t.index ["reverses_entry_id"], name: "idx_bt_billing_credit_entries_reverses", where: "(reverses_entry_id IS NOT NULL)"
    t.index ["source_type", "source_id"], name: "idx_bt_billing_credit_entries_source"
    t.check_constraint "amount_cents <> 0", name: "chk_bt_billing_credit_entries_amount"
  end

  create_table "better_together_billing_credit_lots", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "credit_account_id", null: false
    t.uuid "granted_by_id"
    t.string "origin", null: false
    t.bigint "amount_cents", null: false
    t.bigint "remaining_cents", null: false
    t.string "purposes", default: [], null: false, array: true
    t.boolean "promotional", default: false, null: false
    t.string "note"
    t.datetime "expires_at"
    t.index ["credit_account_id", "expires_at"], name: "idx_bt_billing_credit_lots_account_expiry"
    t.index ["expires_at"], name: "idx_bt_billing_credit_lots_expiring", where: "(remaining_cents > 0)"
    t.index ["granted_by_id"], name: "idx_bt_billing_credit_lots_granted_by"
    t.index ["id", "platform_id"], name: "idx_bt_billing_credit_lots_id_platform", unique: true
    t.index ["platform_id"], name: "idx_bt_billing_credit_lots_platform"
    t.check_constraint "amount_cents > 0 AND remaining_cents >= 0 AND remaining_cents <= amount_cents", name: "chk_bt_billing_credit_lots_bounds"
  end

  create_table "better_together_billing_default_addresses", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "person_id", null: false
    t.uuid "address_id", null: false
    t.string "kind", null: false
    t.index ["address_id"], name: "idx_bt_billing_default_addresses_address"
    t.index ["platform_id", "person_id", "kind"], name: "idx_bt_billing_default_addresses_person_kind", unique: true
    t.index ["platform_id"], name: "idx_bt_billing_default_addresses_platform"
  end

  create_table "better_together_billing_entitlement_grants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "entitlement_id", null: false
    t.string "grant_key", null: false
    t.string "kind", null: false
    t.jsonb "parameters", default: {}, null: false
    t.string "applied_type"
    t.uuid "applied_id"
    t.boolean "owned", default: false, null: false
    t.string "quota_type"
    t.bigint "amount", default: 0, null: false
    t.string "status", default: "applied", null: false
    t.datetime "released_at"
    t.index ["applied_type", "applied_id"], name: "idx_bt_billing_ent_grants_applied"
    t.index ["entitlement_id", "grant_key"], name: "idx_bt_billing_ent_grants_key", unique: true
    t.index ["platform_id"], name: "idx_bt_billing_ent_grants_platform"
    t.index ["quota_type", "status"], name: "idx_bt_billing_ent_grants_quota", where: "((kind)::text = 'quota_allowance'::text)"
    t.check_constraint "amount >= 0", name: "chk_bt_billing_ent_grants_amount"
  end

  create_table "better_together_billing_entitlements", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "beneficiary_type", null: false
    t.uuid "beneficiary_id", null: false
    t.uuid "pay_subscription_id"
    t.uuid "order_id"
    t.string "status", default: "active", null: false
    t.datetime "starts_at", null: false
    t.datetime "ends_at"
    t.datetime "grace_ends_at"
    t.uuid "product_id", null: false
    t.integer "quantity", default: 1, null: false
    t.index ["beneficiary_type", "beneficiary_id"], name: "idx_bt_billing_entitlements_beneficiary"
    t.index ["id", "platform_id"], name: "idx_bt_billing_entitlements_id_platform", unique: true
    t.index ["order_id", "product_id"], name: "idx_bt_billing_entitlements_order_product", unique: true, where: "((order_id IS NOT NULL) AND (product_id IS NOT NULL))"
    t.index ["pay_subscription_id"], name: "idx_bt_billing_entitlements_subscription", unique: true, where: "(pay_subscription_id IS NOT NULL)"
    t.index ["platform_id", "beneficiary_type", "beneficiary_id", "product_id"], name: "idx_bt_billing_entitlements_one_live", unique: true, where: "(((status)::text = ANY (ARRAY[('active'::character varying)::text, ('grace'::character varying)::text])) AND (pay_subscription_id IS NOT NULL))"
    t.index ["platform_id"], name: "idx_bt_billing_entitlements_platform"
    t.index ["product_id"], name: "idx_bt_billing_entitlements_product"
    t.check_constraint "(pay_subscription_id IS NOT NULL) <> (order_id IS NOT NULL)", name: "chk_bt_billing_entitlements_one_source"
  end

  create_table "better_together_billing_events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "billable_owner_type"
    t.uuid "billable_owner_id"
    t.string "beneficiary_type"
    t.uuid "beneficiary_id"
    t.string "subject_type"
    t.uuid "subject_id"
    t.string "outcome_kind"
    t.string "processor", null: false
    t.string "event_type", null: false
    t.string "event_id", null: false
    t.text "payload", null: false
    t.string "processing_status", default: "pending", null: false
    t.text "error_message"
    t.integer "attempt_count", default: 0, null: false
    t.integer "replay_count", default: 0, null: false
    t.string "dead_letter_reason"
    t.string "last_replay_requested_by_type"
    t.uuid "last_replay_requested_by_id"
    t.datetime "first_received_at"
    t.datetime "processor_event_created_at"
    t.datetime "last_attempted_at"
    t.datetime "claimed_at"
    t.datetime "processed_at"
    t.datetime "payload_redacted_at"
    t.datetime "dead_lettered_at"
    t.datetime "last_replayed_at"
    t.index ["beneficiary_type", "beneficiary_id"], name: "idx_bt_billing_events_beneficiary"
    t.index ["billable_owner_type", "billable_owner_id"], name: "idx_bt_billing_events_owner"
    t.index ["dead_lettered_at"], name: "idx_bt_billing_events_dead_lettered_at"
    t.index ["last_attempted_at"], name: "idx_bt_billing_events_last_attempted_at"
    t.index ["outcome_kind"], name: "idx_bt_billing_events_outcome_kind"
    t.index ["payload_redacted_at"], name: "idx_bt_billing_events_payload_redacted_at"
    t.index ["platform_id"], name: "idx_bt_billing_events_platform"
    t.index ["processing_status"], name: "idx_bt_billing_events_processing_status"
    t.index ["processor", "event_id"], name: "idx_bt_billing_events_processor_event", unique: true
    t.index ["subject_type", "subject_id"], name: "idx_bt_billing_events_subject"
  end

  create_table "better_together_billing_grants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "kind", null: false
    t.jsonb "parameters", default: {}, null: false
    t.integer "position", default: 0, null: false
    t.uuid "product_id", null: false
    t.index ["id", "platform_id"], name: "idx_bt_billing_plan_grants_id_platform", unique: true
    t.index ["platform_id"], name: "idx_bt_billing_plan_grants_platform"
    t.index ["product_id"], name: "idx_bt_billing_plan_grants_product"
  end

  create_table "better_together_billing_hosted_accounts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "status", default: "active", null: false
    t.datetime "suspended_at"
    t.uuid "suspended_by_id"
    t.text "suspension_reason"
    t.index ["platform_id"], name: "idx_bt_billing_hosted_accounts_platform", unique: true
  end

  create_table "better_together_billing_line_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "order_id", null: false
    t.string "purchasable_type", null: false
    t.uuid "purchasable_id", null: false
    t.integer "quantity", default: 1, null: false
    t.integer "unit_amount_cents", null: false
    t.string "currency", null: false
    t.integer "position", default: 0, null: false
    t.integer "tax_cents", default: 0, null: false
    t.integer "included_tax_cents", default: 0, null: false
    t.uuid "tax_category_id"
    t.boolean "rolled_over", default: false, null: false
    t.index ["id", "platform_id"], name: "idx_bt_billing_line_items_id_platform", unique: true
    t.index ["order_id"], name: "idx_bt_billing_line_items_order"
    t.index ["platform_id"], name: "idx_bt_billing_line_items_platform"
    t.index ["purchasable_type", "purchasable_id"], name: "idx_bt_billing_line_items_purchasable"
    t.index ["tax_category_id"], name: "idx_bt_billing_line_items_tax_category"
  end

  create_table "better_together_billing_notification_receipts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "recipient_id", null: false
    t.string "kind", null: false
    t.string "audience", null: false
    t.string "dedupe_key", null: false
    t.index ["platform_id", "recipient_id", "kind", "dedupe_key"], name: "idx_bt_billing_notif_receipts_unique", unique: true
    t.index ["platform_id"], name: "idx_bt_billing_notif_receipts_platform"
    t.index ["recipient_id"], name: "idx_bt_billing_notif_receipts_recipient"
  end

  create_table "better_together_billing_offline_payments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "order_id", null: false
    t.uuid "payment_id", null: false
    t.uuid "confirmed_by_id"
    t.string "processor", null: false
    t.string "status", default: "awaiting", null: false
    t.string "grant_on", default: "confirmed", null: false
    t.boolean "seller_assisted", default: false, null: false
    t.integer "platform_fee_cents", default: 0, null: false
    t.integer "claim_count", default: 0, null: false
    t.string "rejection_reason"
    t.date "received_on"
    t.text "buyer_reference"
    t.text "seller_reference"
    t.text "instructions_snapshot"
    t.datetime "expires_at"
    t.datetime "claimed_at"
    t.datetime "confirmed_at"
    t.datetime "received_at"
    t.datetime "cleared_at"
    t.datetime "bounced_at"
    t.datetime "rejected_at"
    t.datetime "expired_at"
    t.datetime "cancelled_at"
    t.datetime "last_reminded_at"
    t.boolean "self_confirmed", default: false, null: false
    t.index ["confirmed_by_id"], name: "idx_bt_billing_offline_payments_confirmed_by"
    t.index ["id", "platform_id"], name: "idx_bt_billing_offline_payments_id_platform", unique: true
    t.index ["order_id"], name: "idx_bt_billing_offline_payments_order"
    t.index ["payment_id"], name: "idx_bt_billing_offline_payments_payment", unique: true
    t.index ["platform_id", "status"], name: "idx_bt_billing_offline_payments_status"
    t.index ["platform_id"], name: "idx_bt_billing_offline_payments_platform"
    t.index ["status", "expires_at"], name: "idx_bt_billing_offline_payments_status_expires"
  end

  create_table "better_together_billing_order_agreement_acceptances", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "order_id", null: false
    t.uuid "agreement_id", null: false
    t.uuid "signer_id", null: false
    t.string "on_behalf_of_type"
    t.uuid "on_behalf_of_id"
    t.string "agreement_identifier", null: false
    t.string "agreement_content_digest", null: false
    t.string "acceptance_method", null: false
    t.datetime "accepted_at", null: false
    t.index ["agreement_id"], name: "idx_bt_billing_order_acc_agreement"
    t.index ["order_id", "agreement_id"], name: "idx_bt_billing_order_acc_unique", unique: true
    t.index ["platform_id"], name: "idx_bt_billing_order_acc_platform"
    t.index ["signer_id"], name: "idx_bt_billing_order_acc_signer"
  end

  create_table "better_together_billing_order_documents", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "order_id", null: false
    t.uuid "upload_id", null: false
    t.string "kind", null: false
    t.string "fingerprint", null: false
    t.string "time_zone", null: false
    t.string "locale"
    t.datetime "generated_at", null: false
    t.datetime "superseded_at"
    t.index ["order_id", "kind"], name: "idx_bt_billing_order_docs_current", unique: true, where: "(superseded_at IS NULL)"
    t.index ["platform_id"], name: "idx_bt_billing_order_docs_platform"
    t.index ["upload_id"], name: "idx_bt_billing_order_docs_upload", unique: true
  end

  create_table "better_together_billing_orders", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "seller_type"
    t.uuid "seller_id"
    t.uuid "buyer_id", null: false
    t.string "on_behalf_of_type"
    t.uuid "on_behalf_of_id"
    t.string "subject_type"
    t.uuid "subject_id"
    t.string "number", null: false
    t.string "purpose", null: false
    t.string "status", default: "draft", null: false
    t.string "currency", null: false
    t.integer "subtotal_cents", default: 0, null: false
    t.integer "total_cents", default: 0, null: false
    t.datetime "placed_at"
    t.datetime "expires_at"
    t.datetime "paid_at"
    t.datetime "cancelled_at"
    t.uuid "pay_subscription_id"
    t.string "renewal_payment_method"
    t.text "buyer_email"
    t.text "billing_address"
    t.string "placed_locale"
    t.string "document_locale"
    t.integer "tax_cents", default: 0, null: false
    t.integer "included_tax_cents", default: 0, null: false
    t.string "tax_country_iso"
    t.string "tax_region_code"
    t.uuid "tax_settlement_id"
    t.boolean "prices_include_tax"
    t.uuid "tax_registration_id"
    t.string "review_reason"
    t.bigint "calculated_total_cents"
    t.bigint "calculated_tax_cents"
    t.uuid "billing_address_id"
    t.index ["billing_address_id"], name: "idx_bt_billing_orders_billing_address"
    t.index ["buyer_id", "created_at"], name: "idx_bt_billing_orders_buyer_created", order: { created_at: :desc }
    t.index ["buyer_id"], name: "idx_bt_billing_orders_buyer"
    t.index ["id", "platform_id"], name: "idx_bt_billing_orders_id_platform", unique: true
    t.index ["on_behalf_of_type", "on_behalf_of_id"], name: "idx_bt_billing_orders_on_behalf_of"
    t.index ["pay_subscription_id"], name: "idx_bt_billing_orders_pay_subscription"
    t.index ["platform_id", "created_at"], name: "idx_bt_billing_orders_platform_created", order: { created_at: :desc }
    t.index ["platform_id", "number"], name: "idx_bt_billing_orders_number", unique: true
    t.index ["platform_id"], name: "idx_bt_billing_orders_platform"
    t.index ["seller_type", "seller_id"], name: "idx_bt_billing_orders_seller"
    t.index ["status", "expires_at"], name: "idx_bt_billing_orders_status_expires"
    t.index ["subject_type", "subject_id"], name: "idx_bt_billing_orders_subject"
    t.index ["tax_registration_id"], name: "idx_bt_billing_orders_tax_registration"
    t.index ["tax_settlement_id"], name: "idx_bt_billing_orders_tax_settlement"
  end

  create_table "better_together_billing_payments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "order_id", null: false
    t.string "processor", null: false
    t.string "status", default: "pending", null: false
    t.integer "amount_cents", null: false
    t.string "currency", null: false
    t.string "idempotency_key", null: false
    t.string "processor_reference"
    t.string "processor_session_reference"
    t.string "failure_code"
    t.uuid "pay_charge_id"
    t.datetime "paid_at"
    t.datetime "failed_at"
    t.integer "checkout_attempts", default: 0, null: false
    t.index ["id", "platform_id"], name: "idx_bt_billing_payments_id_platform", unique: true
    t.index ["order_id"], name: "idx_bt_billing_payments_order"
    t.index ["pay_charge_id"], name: "idx_bt_billing_payments_pay_charge", unique: true, where: "(pay_charge_id IS NOT NULL)"
    t.index ["platform_id", "idempotency_key"], name: "idx_bt_billing_payments_idempotency", unique: true
    t.index ["platform_id"], name: "idx_bt_billing_payments_platform"
    t.index ["processor", "processor_reference"], name: "idx_bt_billing_payments_reference"
    t.index ["processor", "processor_session_reference"], name: "idx_bt_billing_payments_session", where: "(processor_session_reference IS NOT NULL)"
    t.index ["status"], name: "idx_bt_billing_payments_status"
  end

  create_table "better_together_billing_prices", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "product_id", null: false
    t.integer "amount_cents", default: 0, null: false
    t.string "currency", null: false
    t.boolean "active", default: true, null: false
    t.datetime "archived_at"
    t.string "processor_price_id"
    t.string "kind", default: "one_time", null: false
    t.string "interval"
    t.integer "interval_count", default: 1, null: false
    t.string "lookup_key"
    t.boolean "primary", default: false, null: false
    t.string "term_end_kind", default: "length", null: false
    t.date "term_ends_on"
    t.date "term_starts_on"
    t.boolean "term_repeats", default: false, null: false
    t.string "short_first_term", default: "prorated", null: false
    t.integer "min_days_left", default: 1, null: false
    t.index ["id", "platform_id"], name: "idx_bt_billing_prices_id_platform", unique: true
    t.index ["platform_id", "lookup_key"], name: "idx_bt_billing_prices_lookup_key", unique: true, where: "(lookup_key IS NOT NULL)"
    t.index ["platform_id"], name: "idx_bt_billing_prices_platform"
    t.index ["product_id", "kind"], name: "idx_bt_billing_prices_one_primary", unique: true, where: "\"primary\""
    t.index ["product_id"], name: "idx_bt_billing_prices_product"
    t.check_constraint "term_end_kind::text = 'length'::text AND term_ends_on IS NULL AND term_starts_on IS NULL AND term_repeats = false OR term_end_kind::text = 'fixed_date'::text AND term_ends_on IS NOT NULL", name: "chk_bt_billing_prices_term_end"
  end

  create_table "better_together_billing_processor_settings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "seller_type"
    t.uuid "seller_id"
    t.string "processor", null: false
    t.boolean "enabled", default: false, null: false
    t.integer "hold_hours", default: 72, null: false
    t.string "grant_on"
    t.string "purposes", default: ["subscription", "one_time", "ticket", "exchange"], null: false, array: true
    t.text "settings", null: false
    t.datetime "acknowledged_at"
    t.uuid "acknowledged_by_id"
    t.index ["acknowledged_by_id"], name: "idx_bt_billing_proc_settings_ack_by"
    t.index ["enabled"], name: "idx_bt_billing_proc_settings_enabled"
    t.index ["platform_id", "processor"], name: "idx_bt_billing_proc_settings_platform_method", unique: true, where: "(seller_id IS NULL)"
    t.index ["platform_id", "seller_type", "seller_id", "processor"], name: "idx_bt_billing_proc_settings_seller_method", unique: true, where: "(seller_id IS NOT NULL)"
    t.index ["platform_id"], name: "idx_bt_billing_proc_settings_platform"
    t.index ["seller_type", "seller_id"], name: "idx_bt_billing_proc_settings_seller"
  end

  create_table "better_together_billing_products", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "seller_type"
    t.uuid "seller_id"
    t.string "identifier", null: false
    t.string "type", default: "BetterTogether::Billing::Product", null: false
    t.boolean "active", default: true, null: false
    t.boolean "listed", default: false, null: false
    t.boolean "restricted_to_members", default: false, null: false
    t.boolean "restricted_to_subscribers", default: false, null: false
    t.uuid "tax_category_id"
    t.string "lifetime", default: "until_used", null: false
    t.integer "term_length"
    t.string "term_unit"
    t.string "processor"
    t.string "processor_product_id"
    t.jsonb "metadata", default: {}, null: false
    t.string "sync_status", default: "synced", null: false
    t.string "sync_error"
    t.datetime "sync_attempted_at"
    t.datetime "synced_to_processor_at"
    t.integer "grace_days", default: 7, null: false
    t.integer "renewal_lead_days", default: 14, null: false
    t.boolean "manages_processor_product", default: true, null: false
    t.string "accepted_payment_methods", default: [], null: false, array: true
    t.string "latest_processor_event_id"
    t.index ["id", "platform_id"], name: "idx_bt_billing_products_id_platform", unique: true
    t.index ["platform_id", "identifier"], name: "idx_bt_billing_products_platform_identifier", unique: true, where: "(seller_id IS NULL)"
    t.index ["platform_id", "seller_type", "seller_id", "identifier"], name: "idx_bt_billing_products_seller_identifier", unique: true, where: "(seller_id IS NOT NULL)"
    t.index ["platform_id"], name: "idx_bt_billing_products_platform"
    t.index ["tax_category_id"], name: "idx_bt_billing_products_tax_category"
  end

  create_table "better_together_billing_promotion_redemptions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "promotion_id", null: false
    t.uuid "credit_lot_id", null: false
    t.uuid "person_id"
    t.index ["credit_lot_id"], name: "idx_bt_billing_promo_redemptions_lot", unique: true
    t.index ["person_id"], name: "idx_bt_billing_promo_redemptions_person"
    t.index ["platform_id"], name: "idx_bt_billing_promo_redemptions_platform"
    t.index ["promotion_id", "person_id"], name: "idx_bt_billing_promo_redemptions_once", unique: true
  end

  create_table "better_together_billing_promotions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "created_by_id"
    t.string "code_digest", null: false
    t.bigint "amount_cents", null: false
    t.string "currency", null: false
    t.integer "credit_expires_after_days"
    t.string "purposes", default: [], null: false, array: true
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.integer "max_redemptions"
    t.integer "redemptions_count", default: 0, null: false
    t.boolean "new_members_only", default: false, null: false
    t.boolean "active", default: true, null: false
    t.index ["created_by_id"], name: "idx_bt_billing_promotions_created_by"
    t.index ["id", "platform_id"], name: "idx_bt_billing_promotions_id_platform", unique: true
    t.index ["platform_id", "code_digest"], name: "idx_bt_billing_promotions_code", unique: true
    t.index ["platform_id"], name: "idx_bt_billing_promotions_platform"
    t.check_constraint "amount_cents > 0", name: "chk_bt_billing_promotions_amount"
    t.check_constraint "credit_expires_after_days IS NULL OR credit_expires_after_days > 0", name: "chk_bt_billing_promotions_days"
    t.check_constraint "max_redemptions IS NULL OR max_redemptions > 0 AND redemptions_count <= max_redemptions", name: "chk_bt_billing_promotions_cap"
    t.check_constraint "redemptions_count >= 0", name: "chk_bt_billing_promotions_count"
  end

  create_table "better_together_billing_purchase_requirements", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "dependent_type", null: false
    t.uuid "dependent_id", null: false
    t.string "prerequisite_type"
    t.uuid "prerequisite_id"
    t.string "prerequisite_kind"
    t.string "met_by", default: "either", null: false
    t.boolean "required", default: false, null: false
    t.string "on_prerequisite_end", default: "keep", null: false
    t.index ["dependent_type", "dependent_id", "prerequisite_kind"], name: "idx_bt_billing_purchase_requirements_one_kind", unique: true, where: "(prerequisite_kind IS NOT NULL)"
    t.index ["dependent_type", "dependent_id", "prerequisite_type", "prerequisite_id"], name: "idx_bt_billing_purchase_requirements_one_specific", unique: true, where: "(prerequisite_id IS NOT NULL)"
    t.index ["dependent_type", "dependent_id"], name: "idx_bt_billing_purchase_requirements_dependent"
    t.index ["platform_id"], name: "idx_bt_billing_purchase_requirements_platform"
    t.index ["prerequisite_type", "prerequisite_id"], name: "idx_bt_billing_purchase_requirements_prerequisite"
    t.check_constraint "(prerequisite_id IS NULL) <> (prerequisite_kind IS NULL)", name: "chk_bt_billing_purchase_requirements_one_target"
  end

  create_table "better_together_billing_refund_requests", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "order_id", null: false
    t.uuid "requester_id", null: false
    t.integer "amount_cents"
    t.integer "approved_amount_cents"
    t.string "currency", null: false
    t.string "reason", null: false
    t.string "status", default: "pending", null: false
    t.text "details"
    t.text "decision_note"
    t.datetime "decided_at"
    t.uuid "decided_by_id"
    t.index ["decided_by_id"], name: "idx_bt_billing_refund_requests_decided_by"
    t.index ["order_id"], name: "idx_bt_billing_refund_requests_one_pending", unique: true, where: "((status)::text = 'pending'::text)"
    t.index ["order_id"], name: "idx_bt_billing_refund_requests_order"
    t.index ["platform_id", "status"], name: "idx_bt_billing_refund_requests_status"
    t.index ["platform_id"], name: "idx_bt_billing_refund_requests_platform"
    t.index ["requester_id"], name: "idx_bt_billing_refund_requests_requester"
  end

  create_table "better_together_billing_refunds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "payment_id", null: false
    t.uuid "recorded_by_id"
    t.integer "amount_cents", null: false
    t.integer "tax_cents", default: 0, null: false
    t.string "currency", null: false
    t.string "status", default: "pending", null: false
    t.string "reason"
    t.string "idempotency_key", null: false
    t.string "processor_reference"
    t.index ["payment_id"], name: "idx_bt_billing_refunds_payment"
    t.index ["platform_id", "idempotency_key"], name: "idx_bt_billing_refunds_idempotency", unique: true
    t.index ["platform_id", "payment_id", "processor_reference"], name: "idx_bt_billing_refunds_reference", unique: true, where: "(processor_reference IS NOT NULL)"
    t.index ["platform_id"], name: "idx_bt_billing_refunds_platform"
    t.index ["recorded_by_id"], name: "idx_bt_billing_refunds_recorded_by"
  end

  create_table "better_together_billing_subscription_periods", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "subscription_term_id", null: false
    t.uuid "order_id"
    t.integer "sequence", null: false
    t.datetime "starts_at", null: false
    t.datetime "ends_at", null: false
    t.string "status", default: "pending", null: false
    t.string "blocked_reason"
    t.datetime "paid_at"
    t.index ["id", "platform_id"], name: "idx_bt_billing_sub_periods_id_platform", unique: true
    t.index ["order_id"], name: "idx_bt_billing_sub_periods_order", unique: true, where: "(order_id IS NOT NULL)"
    t.index ["platform_id"], name: "idx_bt_billing_sub_periods_platform"
    t.index ["status", "ends_at"], name: "idx_bt_billing_sub_periods_status_ends"
    t.index ["subscription_term_id", "sequence"], name: "idx_bt_billing_sub_periods_sequence", unique: true
    t.check_constraint "sequence >= 0 AND ends_at > starts_at", name: "chk_bt_billing_sub_periods_shape"
  end

  create_table "better_together_billing_subscription_terms", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "pay_subscription_id", null: false
    t.uuid "plan_id", null: false
    t.string "beneficiary_type"
    t.uuid "beneficiary_id"
    t.string "payment_method", null: false
    t.bigint "unit_amount_cents", null: false
    t.string "currency", null: false
    t.datetime "anchor_at", null: false
    t.integer "anchor_sequence", default: 0, null: false
    t.datetime "grace_ends_at"
    t.uuid "pending_plan_id"
    t.datetime "pending_plan_requested_at"
    t.uuid "pending_plan_order_id"
    t.uuid "price_id", null: false
    t.uuid "pending_price_id"
    t.boolean "rolled_over", default: false, null: false
    t.index ["beneficiary_type", "beneficiary_id"], name: "idx_bt_billing_sub_terms_beneficiary"
    t.index ["grace_ends_at"], name: "idx_bt_billing_sub_terms_grace", where: "(grace_ends_at IS NOT NULL)"
    t.index ["id", "platform_id"], name: "idx_bt_billing_sub_terms_id_platform", unique: true
    t.index ["pay_subscription_id"], name: "idx_bt_billing_sub_terms_subscription", unique: true
    t.index ["pending_plan_id"], name: "idx_bt_billing_terms_pending_plan"
    t.index ["pending_plan_order_id"], name: "idx_bt_billing_terms_pending_order"
    t.index ["pending_price_id"], name: "idx_bt_billing_terms_pending_price"
    t.index ["plan_id"], name: "idx_bt_billing_sub_terms_plan"
    t.index ["platform_id", "created_at"], name: "idx_bt_billing_sub_terms_platform_created", order: { created_at: :desc }
    t.index ["platform_id"], name: "idx_bt_billing_sub_terms_platform"
    t.index ["price_id"], name: "idx_bt_billing_sub_terms_price"
    t.check_constraint "unit_amount_cents >= 0 AND anchor_sequence >= 0", name: "chk_bt_billing_sub_terms_amounts"
  end

  create_table "better_together_billing_tax_categories", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "identifier", null: false
    t.boolean "taxable", default: true, null: false
    t.index ["id", "platform_id"], name: "idx_bt_billing_tax_categories_id_platform", unique: true
    t.index ["platform_id", "identifier"], name: "idx_bt_billing_tax_categories_identifier", unique: true
    t.index ["platform_id"], name: "idx_bt_billing_tax_categories_platform"
  end

  create_table "better_together_billing_tax_lines", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "order_id", null: false
    t.uuid "line_item_id", null: false
    t.uuid "tax_rate_id"
    t.string "authority", default: "other", null: false
    t.text "registration_number"
    t.decimal "rate", precision: 8, scale: 5, null: false
    t.integer "amount_cents", null: false
    t.boolean "included", default: false, null: false
    t.index ["line_item_id"], name: "idx_bt_billing_tax_lines_line_item"
    t.index ["order_id"], name: "idx_bt_billing_tax_lines_order"
    t.index ["platform_id"], name: "idx_bt_billing_tax_lines_platform"
  end

  create_table "better_together_billing_tax_rates", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "tax_zone_id", null: false
    t.uuid "tax_category_id"
    t.string "authority", default: "other", null: false
    t.decimal "rate", precision: 8, scale: 5, null: false
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.datetime "discarded_at"
    t.index ["id", "platform_id"], name: "idx_bt_billing_tax_rates_id_platform", unique: true
    t.index ["platform_id"], name: "idx_bt_billing_tax_rates_platform"
    t.index ["tax_zone_id"], name: "idx_bt_billing_tax_rates_zone"
  end

  create_table "better_together_billing_tax_registrations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "seller_type"
    t.uuid "seller_id"
    t.string "country_iso", null: false
    t.string "region_code"
    t.string "status", default: "registered", null: false
    t.boolean "prices_include_tax"
    t.text "registration_number"
    t.datetime "effective_from", null: false
    t.uuid "country_id"
    t.uuid "state_id"
    t.datetime "effective_to"
    t.index ["country_id"], name: "idx_bt_billing_tax_registrations_country_id"
    t.index ["id", "platform_id"], name: "idx_bt_billing_tax_registrations_id_platform", unique: true
    t.index ["platform_id"], name: "idx_bt_billing_tax_registrations_platform"
    t.index ["seller_type", "seller_id"], name: "idx_bt_billing_tax_registrations_seller"
    t.index ["state_id"], name: "idx_bt_billing_tax_registrations_state_id"
  end

  create_table "better_together_billing_tax_zones", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "country_id", null: false
    t.uuid "state_id"
    t.uuid "settlement_id"
    t.index ["id", "platform_id"], name: "idx_bt_billing_tax_zones_id_platform", unique: true
    t.index ["platform_id", "country_id", "state_id", "settlement_id"], name: "idx_bt_billing_tax_zones_place"
    t.index ["platform_id"], name: "idx_bt_billing_tax_zones_platform"
    t.index ["settlement_id"], name: "idx_bt_billing_tax_zones_settlement"
  end

  create_table "better_together_calendar_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "calendar_id"
    t.string "schedulable_type"
    t.uuid "schedulable_id"
    t.datetime "starts_at", null: false
    t.datetime "ends_at"
    t.decimal "duration_minutes"
    t.uuid "event_id", null: false
    t.uuid "platform_id"
    t.index ["calendar_id", "event_id"], name: "by_calendar_and_event", unique: true
    t.index ["calendar_id"], name: "index_better_together_calendar_entries_on_calendar_id"
    t.index ["ends_at"], name: "bt_calendar_events_by_ends_at"
    t.index ["event_id"], name: "bt_calendar_entries_by_event"
    t.index ["platform_id"], name: "index_better_together_calendar_entries_on_platform_id"
    t.index ["schedulable_type", "schedulable_id"], name: "index_better_together_calendar_entries_on_schedulable"
    t.index ["starts_at"], name: "bt_calendar_events_by_starts_at"
  end

  create_table "better_together_calendars", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "community_id", null: false
    t.uuid "creator_id"
    t.string "identifier", limit: 100, null: false
    t.string "locale", limit: 5, default: "en", null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.boolean "protected", default: false, null: false
    t.string "subscription_token"
    t.uuid "platform_id"
    t.index ["community_id"], name: "by_better_together_calendars_community"
    t.index ["creator_id"], name: "by_better_together_calendars_creator"
    t.index ["identifier", "platform_id"], name: "idx_bt_calendars_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["locale"], name: "by_better_together_calendars_locale"
    t.index ["platform_id"], name: "index_better_together_calendars_on_platform_id"
    t.index ["privacy"], name: "by_better_together_calendars_privacy"
    t.index ["subscription_token"], name: "index_better_together_calendars_on_subscription_token", unique: true
  end

  create_table "better_together_calls_for_interest", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "type", default: "BetterTogether::CallForInterest", null: false
    t.uuid "creator_id"
    t.string "identifier", limit: 100, null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.string "interestable_type"
    t.uuid "interestable_id"
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.uuid "platform_id"
    t.index ["creator_id"], name: "by_better_together_calls_for_interest_creator"
    t.index ["ends_at"], name: "bt_calls_for_interest_by_ends_at"
    t.index ["identifier", "platform_id"], name: "idx_bt_calls_for_interest_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["interestable_type", "interestable_id"], name: "index_better_together_calls_for_interest_on_interestable"
    t.index ["platform_id"], name: "index_better_together_calls_for_interest_on_platform_id"
    t.index ["privacy"], name: "by_better_together_calls_for_interest_privacy"
    t.index ["starts_at"], name: "bt_calls_for_interest_by_starts_at"
  end

  create_table "better_together_categories", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.integer "position", null: false
    t.boolean "protected", default: false, null: false
    t.string "type", default: "BetterTogether::Category", null: false
    t.string "icon", default: "fas fa-icons", null: false
    t.uuid "platform_id"
    t.string "privacy", limit: 50, default: "public", null: false
    t.string "color"
    t.index ["identifier", "type", "platform_id"], name: "idx_bt_categories_on_identifier_type_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_categories_on_platform_id"
    t.index ["privacy"], name: "by_better_together_categories_privacy"
  end

  create_table "better_together_categorizations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "category_type", null: false
    t.uuid "category_id", null: false
    t.string "categorizable_type", null: false
    t.uuid "categorizable_id", null: false
    t.uuid "platform_id"
    t.index ["categorizable_type", "categorizable_id"], name: "index_better_together_categorizations_on_categorizable"
    t.index ["category_type", "category_id"], name: "index_better_together_categorizations_on_category"
    t.index ["platform_id"], name: "index_better_together_categorizations_on_platform_id"
  end

  create_table "better_together_checklist_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.uuid "checklist_id", null: false
    t.uuid "creator_id"
    t.boolean "protected", default: false, null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.integer "position", null: false
    t.uuid "parent_id"
    t.integer "children_count", default: 0, null: false
    t.uuid "platform_id"
    t.index ["checklist_id", "position"], name: "index_checklist_items_on_checklist_id_and_position"
    t.index ["checklist_id"], name: "by_checklist_item_checklist"
    t.index ["children_count"], name: "index_better_together_checklist_items_on_children_count"
    t.index ["creator_id"], name: "by_better_together_checklist_items_creator"
    t.index ["parent_id"], name: "index_better_together_checklist_items_on_parent_id"
    t.index ["platform_id", "checklist_id", "identifier"], name: "idx_bt_checklist_items_on_platform_parent_identifier", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_checklist_items_on_platform_id"
    t.index ["privacy"], name: "by_better_together_checklist_items_privacy"
  end

  create_table "better_together_checklists", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.uuid "creator_id"
    t.boolean "protected", default: false, null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.boolean "directional", default: false, null: false
    t.uuid "platform_id"
    t.index ["creator_id"], name: "by_better_together_checklists_creator"
    t.index ["identifier", "platform_id"], name: "idx_bt_checklists_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_checklists_on_platform_id"
    t.index ["privacy"], name: "by_better_together_checklists_privacy"
  end

  create_table "better_together_comment_configs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "commentable_type", null: false
    t.uuid "commentable_id", null: false
    t.string "permission", default: "inherit", null: false
    t.string "visibility", default: "inherit", null: false
    t.index ["commentable_type", "commentable_id"], name: "bt_comment_configs_on_commentable", unique: true
  end

  create_table "better_together_comments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "commentable_type", null: false
    t.uuid "commentable_id", null: false
    t.uuid "creator_id"
    t.text "content", default: "", null: false
    t.uuid "platform_id"
    t.index ["commentable_type", "commentable_id"], name: "bt_comments_on_commentable"
    t.index ["creator_id"], name: "by_better_together_comments_creator"
    t.index ["platform_id"], name: "index_better_together_comments_on_platform_id"
  end

  create_table "better_together_communities", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.boolean "host", default: false, null: false
    t.boolean "protected", default: false, null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.uuid "creator_id"
    t.string "type", default: "BetterTogether::Community", null: false
    t.boolean "allow_membership_requests", default: false, null: false
    t.boolean "requires_invitation", default: true, null: false
    t.jsonb "settings", default: {}, null: false
    t.uuid "platform_id"
    t.index ["creator_id"], name: "by_creator"
    t.index ["host"], name: "index_better_together_communities_on_host", unique: true, where: "(host IS TRUE)"
    t.index ["identifier", "platform_id"], name: "idx_bt_communities_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_communities_on_platform_id"
    t.index ["privacy"], name: "by_community_privacy"
  end

  create_table "better_together_contact_details", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "contactable_type", null: false
    t.uuid "contactable_id", null: false
    t.string "type", default: "BetterTogether::ContactDetail", null: false
    t.string "name"
    t.string "role"
    t.uuid "platform_id"
    t.index ["contactable_type", "contactable_id"], name: "index_better_together_contact_details_on_contactable"
    t.index ["platform_id"], name: "index_better_together_contact_details_on_platform_id"
  end

  create_table "better_together_content_blocks", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "type", null: false
    t.string "identifier", limit: 100
    t.jsonb "accessibility_attributes", default: {}, null: false
    t.jsonb "content_settings", default: {}, null: false
    t.jsonb "css_settings", default: {}, null: false
    t.jsonb "data_attributes", default: {}, null: false
    t.jsonb "html_attributes", default: {}, null: false
    t.jsonb "layout_settings", default: {}, null: false
    t.jsonb "media_settings", default: {}, null: false
    t.jsonb "content_data", default: {}
    t.uuid "creator_id"
    t.string "privacy", limit: 50, default: "private", null: false
    t.boolean "visible", default: true, null: false
    t.jsonb "content_area_settings", default: {}, null: false
    t.boolean "protected", default: false, null: false
    t.uuid "platform_id"
    t.index ["creator_id"], name: "by_better_together_content_blocks_creator"
    t.index ["identifier", "platform_id"], name: "idx_bt_content_blocks_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_content_blocks_on_platform_id"
    t.index ["privacy"], name: "by_better_together_content_blocks_privacy"
  end

  create_table "better_together_content_links", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "link_type", default: "website", null: false
    t.string "url", null: false
    t.string "scheme"
    t.string "host"
    t.boolean "external"
    t.boolean "valid_link"
    t.datetime "last_checked_at"
    t.string "latest_status_code"
    t.text "error_message"
    t.index ["external"], name: "index_better_together_content_links_on_external"
    t.index ["host"], name: "index_better_together_content_links_on_host"
    t.index ["last_checked_at"], name: "index_better_together_content_links_on_last_checked_at"
    t.index ["latest_status_code"], name: "index_better_together_content_links_on_latest_status_code"
    t.index ["link_type"], name: "index_better_together_content_links_on_link_type"
    t.index ["url"], name: "index_better_together_content_links_on_url"
    t.index ["valid_link"], name: "index_better_together_content_links_on_valid_link"
  end

  create_table "better_together_content_page_blocks", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "page_id", null: false
    t.uuid "block_id", null: false
    t.integer "position", null: false
    t.index ["block_id"], name: "index_better_together_content_page_blocks_on_block_id"
    t.index ["page_id", "block_id", "position"], name: "content_page_blocks_on_page_block_and_position"
    t.index ["page_id", "block_id"], name: "content_page_blocks_on_page_and_block", unique: true
    t.index ["page_id"], name: "index_better_together_content_page_blocks_on_page_id"
  end

  create_table "better_together_content_platform_blocks", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "block_id", null: false
    t.index ["block_id"], name: "index_better_together_content_platform_blocks_on_block_id"
    t.index ["platform_id"], name: "index_better_together_content_platform_blocks_on_platform_id"
  end

  create_table "better_together_content_security_findings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "item_id", null: false
    t.uuid "scan_event_id", null: false
    t.uuid "safety_case_id"
    t.string "plane", default: "technical", null: false
    t.string "finding_type", null: false
    t.string "rule_id"
    t.string "severity", null: false
    t.string "confidence", null: false
    t.string "verdict", null: false
    t.text "evidence_summary"
    t.datetime "detected_at", null: false
    t.jsonb "metadata", default: {}, null: false
    t.uuid "platform_id"
    t.index ["item_id"], name: "index_better_together_content_security_findings_on_item_id"
    t.index ["plane"], name: "index_better_together_content_security_findings_on_plane"
    t.index ["platform_id"], name: "index_better_together_content_security_findings_on_platform_id"
    t.index ["safety_case_id"], name: "idx_on_safety_case_id_cd23e91f7d"
    t.index ["scan_event_id"], name: "idx_on_scan_event_id_ec442f9027"
    t.index ["verdict"], name: "index_better_together_content_security_findings_on_verdict"
  end

  create_table "better_together_content_security_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "blob_id", null: false
    t.string "attachable_type", null: false
    t.uuid "attachable_id", null: false
    t.uuid "safety_case_id"
    t.string "attachment_name", null: false
    t.string "source_surface", null: false
    t.string "lifecycle_state", default: "pending_scan", null: false
    t.string "aggregate_verdict", default: "pending_scan", null: false
    t.string "scanner_name"
    t.datetime "scanned_at"
    t.datetime "released_at"
    t.string "last_error_class"
    t.text "last_error_summary"
    t.jsonb "metadata", default: {}, null: false
    t.uuid "platform_id"
    t.index ["attachable_type", "attachable_id", "attachment_name"], name: "index_bt_content_security_items_on_attachment"
    t.index ["blob_id", "attachable_type", "attachable_id", "attachment_name"], name: "index_bt_content_security_items_on_blob_attachment", unique: true
    t.index ["lifecycle_state"], name: "idx_on_lifecycle_state_3c2bac98be"
    t.index ["platform_id"], name: "index_better_together_content_security_items_on_platform_id"
    t.index ["safety_case_id"], name: "index_better_together_content_security_items_on_safety_case_id"
  end

  create_table "better_together_content_security_scan_events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "item_id", null: false
    t.string "status", default: "started", null: false
    t.string "plane", default: "technical", null: false
    t.string "scanner_name", null: false
    t.string "scanner_version"
    t.string "verdict"
    t.string "signature_name"
    t.string "error_class"
    t.text "error_summary"
    t.datetime "started_at", null: false
    t.datetime "finished_at"
    t.jsonb "metadata", default: {}, null: false
    t.uuid "platform_id"
    t.index ["item_id"], name: "index_better_together_content_security_scan_events_on_item_id"
    t.index ["plane"], name: "index_better_together_content_security_scan_events_on_plane"
    t.index ["platform_id"], name: "idx_on_platform_id_16b9dd1ef7"
    t.index ["status"], name: "index_better_together_content_security_scan_events_on_status"
  end

  create_table "better_together_content_security_subjects", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.string "subject_type", null: false
    t.uuid "subject_id", null: false
    t.uuid "active_storage_blob_id"
    t.string "attachment_name", null: false
    t.string "content_id", null: false
    t.string "source_surface", null: false
    t.string "storage_ref", null: false
    t.string "lifecycle_state", default: "pending_scan", null: false
    t.string "aggregate_verdict", default: "review_required", null: false
    t.string "current_visibility_state", default: "private", null: false
    t.string "current_ai_ingestion_state", default: "pending_review", null: false
    t.datetime "released_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id"
    t.index ["active_storage_blob_id"], name: "idx_on_active_storage_blob_id_ddf3b8afcc"
    t.index ["aggregate_verdict"], name: "index_bt_content_security_subjects_on_aggregate_verdict"
    t.index ["content_id"], name: "index_bt_content_security_subjects_on_content_id", unique: true
    t.index ["lifecycle_state"], name: "index_bt_content_security_subjects_on_lifecycle_state"
    t.index ["platform_id"], name: "index_better_together_content_security_subjects_on_platform_id"
    t.index ["subject_type", "subject_id", "attachment_name"], name: "index_bt_content_security_subjects_on_subject_attachment", unique: true
    t.index ["subject_type", "subject_id"], name: "index_better_together_content_security_subjects_on_subject"
  end

  create_table "better_together_conversation_participants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "conversation_id", null: false
    t.uuid "person_id", null: false
    t.uuid "platform_id"
    t.index ["conversation_id"], name: "idx_on_conversation_id_30b3b70bad"
    t.index ["person_id"], name: "index_better_together_conversation_participants_on_person_id"
    t.index ["platform_id"], name: "index_better_together_conversation_participants_on_platform_id"
  end

  create_table "better_together_conversations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "title", null: false
    t.uuid "creator_id", null: false
    t.uuid "platform_id"
    t.index ["creator_id"], name: "index_better_together_conversations_on_creator_id"
    t.index ["platform_id"], name: "index_better_together_conversations_on_platform_id"
  end

  create_table "better_together_email_addresses", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "email", null: false
    t.string "label", null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.uuid "contact_detail_id", null: false
    t.boolean "primary_flag", default: false, null: false
    t.uuid "platform_id"
    t.index ["contact_detail_id", "primary_flag"], name: "index_bt_email_addresses_on_contact_detail_id_and_primary", unique: true, where: "(primary_flag IS TRUE)"
    t.index ["contact_detail_id"], name: "index_better_together_email_addresses_on_contact_detail_id"
    t.index ["platform_id"], name: "index_better_together_email_addresses_on_platform_id"
    t.index ["privacy"], name: "by_better_together_email_addresses_privacy"
  end

  create_table "better_together_event_attendances", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "event_id", null: false
    t.uuid "person_id", null: false
    t.string "status", default: "interested", null: false
    t.uuid "platform_id"
    t.uuid "event_occurrence_id"
    t.index ["event_id", "person_id", "event_occurrence_id"], name: "by_event_person_and_occurrence", unique: true
    t.index ["event_id"], name: "bt_event_attendance_by_event"
    t.index ["event_occurrence_id"], name: "bt_event_attendance_by_occurrence"
    t.index ["person_id"], name: "bt_event_attendance_by_person"
    t.index ["platform_id"], name: "index_better_together_event_attendances_on_platform_id"
  end

  create_table "better_together_event_hosts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "event_id", null: false
    t.string "host_type", null: false
    t.uuid "host_id", null: false
    t.uuid "platform_id"
    t.index ["event_id"], name: "index_better_together_event_hosts_on_event_id"
    t.index ["host_type", "host_id"], name: "index_better_together_event_hosts_on_host"
    t.index ["platform_id"], name: "index_better_together_event_hosts_on_platform_id"
  end

  create_table "better_together_event_occurrences", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "event_id", null: false
    t.date "occurrence_date", null: false
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.boolean "cancelled", default: false, null: false
    t.index ["event_id", "occurrence_date"], name: "by_event_and_occurrence_date", unique: true
    t.index ["event_id"], name: "bt_event_occurrences_by_event"
  end

  create_table "better_together_event_series_sessions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "series_id", null: false
    t.uuid "session_id", null: false
    t.integer "position", default: 0, null: false
    t.index ["series_id"], name: "bt_event_series_sessions_by_series"
    t.index ["session_id"], name: "bt_event_series_sessions_by_session", unique: true
  end

  create_table "better_together_events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "type", default: "BetterTogether::Event", null: false
    t.uuid "creator_id"
    t.string "identifier", limit: 100, null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.integer "duration_minutes"
    t.string "registration_url"
    t.string "timezone", default: "UTC", null: false
    t.uuid "platform_id", null: false
    t.string "source_id"
    t.datetime "source_updated_at"
    t.datetime "last_synced_at"
    t.string "status", default: "draft", null: false
    t.string "federation_visibility", limit: 50, default: "platform_default", null: false
    t.datetime "next_occurrence_at"
    t.boolean "series", default: false, null: false
    t.index ["creator_id"], name: "by_better_together_events_creator"
    t.index ["ends_at"], name: "bt_events_by_ends_at"
    t.index ["federation_visibility"], name: "by_better_together_events_federation_visibility"
    t.index ["identifier", "platform_id"], name: "idx_bt_events_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["next_occurrence_at"], name: "bt_events_by_next_occurrence_at"
    t.index ["platform_id", "source_id"], name: "index_bt_events_on_platform_and_source_id", unique: true, where: "(source_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_events_on_platform_id"
    t.index ["privacy"], name: "by_better_together_events_privacy"
    t.index ["series"], name: "bt_events_by_series"
    t.index ["starts_at"], name: "bt_events_by_starts_at"
    t.index ["status"], name: "by_better_together_events_status"
    t.index ["timezone"], name: "index_better_together_events_on_timezone"
  end

  create_table "better_together_feature_access_grants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.uuid "platform_id", null: false
    t.uuid "person_id", null: false
    t.uuid "granted_by_person_id"
    t.string "feature_key", null: false
    t.string "access_level", null: false
    t.datetime "expires_at"
    t.datetime "revoked_at"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_better_together_feature_access_grants_on_expires_at"
    t.index ["feature_key"], name: "index_better_together_feature_access_grants_on_feature_key"
    t.index ["granted_by_person_id"], name: "idx_on_granted_by_person_id_04c42d5f0d"
    t.index ["person_id"], name: "index_better_together_feature_access_grants_on_person_id"
    t.index ["platform_id", "person_id", "feature_key"], name: "index_bt_feature_access_grants_active_unique", unique: true, where: "(revoked_at IS NULL)"
    t.index ["platform_id"], name: "index_better_together_feature_access_grants_on_platform_id"
    t.index ["revoked_at"], name: "index_better_together_feature_access_grants_on_revoked_at"
  end

  create_table "better_together_federation_access_tokens", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_connection_id"
    t.string "token_digest", null: false
    t.text "scopes", default: "", null: false
    t.datetime "expires_at", null: false
    t.datetime "revoked_at"
    t.datetime "last_used_at"
    t.index ["expires_at"], name: "index_bt_federation_access_tokens_on_expires_at"
    t.index ["platform_connection_id"], name: "index_bt_federation_access_tokens_on_platform_connection_id"
    t.index ["revoked_at"], name: "index_bt_federation_access_tokens_on_revoked_at"
    t.index ["token_digest"], name: "index_bt_federation_access_tokens_on_token_digest", unique: true
  end

  create_table "better_together_federation_content_grants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "federatable_type"
    t.uuid "federatable_id"
    t.uuid "platform_connection_id"
    t.string "status", default: "allowed", null: false
    t.index ["federatable_type", "federatable_id", "platform_connection_id"], name: "bt_federation_content_grants_unique_pair", unique: true
    t.index ["federatable_type", "federatable_id"], name: "bt_federation_content_grants_by_federatable"
    t.index ["platform_connection_id"], name: "bt_federation_content_grants_by_connection"
  end

  create_table "better_together_geography_continents", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.boolean "protected", default: false, null: false
    t.uuid "community_id", null: false
    t.string "privacy", limit: 50, default: "public", null: false
    t.index ["community_id"], name: "by_geography_continent_community"
    t.index ["identifier"], name: "index_better_together_geography_continents_on_identifier", unique: true
    t.index ["privacy"], name: "by_better_together_geography_continents_privacy"
  end

  create_table "better_together_geography_countries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.string "iso_code", limit: 2, null: false
    t.boolean "protected", default: false, null: false
    t.uuid "community_id", null: false
    t.string "privacy", limit: 50, default: "public", null: false
    t.index ["community_id"], name: "by_geography_country_community"
    t.index ["identifier"], name: "index_better_together_geography_countries_on_identifier", unique: true
    t.index ["iso_code"], name: "index_better_together_geography_countries_on_iso_code", unique: true
    t.index ["privacy"], name: "by_better_together_geography_countries_privacy"
  end

  create_table "better_together_geography_country_continents", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "country_id"
    t.uuid "continent_id"
    t.index ["continent_id"], name: "country_continent_by_continent"
    t.index ["country_id", "continent_id"], name: "index_country_continents_on_country_and_continent", unique: true
    t.index ["country_id"], name: "country_continent_by_country"
  end

  create_table "better_together_geography_geospatial_spaces", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "geospatial_type"
    t.uuid "geospatial_id"
    t.integer "position", null: false
    t.boolean "primary_flag", default: false, null: false
    t.uuid "space_id"
    t.index ["geospatial_id", "primary_flag"], name: "index_geospatial_spaces_on_geospatial_id_and_primary", unique: true, where: "(primary_flag IS TRUE)"
    t.index ["geospatial_type", "geospatial_id"], name: "index_better_together_geography_geospatial_spaces_on_geospatial"
    t.index ["space_id"], name: "index_better_together_geography_geospatial_spaces_on_space_id"
  end

  create_table "better_together_geography_locatable_locations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "creator_id"
    t.string "location_type"
    t.uuid "location_id"
    t.string "locatable_type", null: false
    t.uuid "locatable_id", null: false
    t.string "name"
    t.string "resolution_method"
    t.datetime "resolved_at"
    t.index ["creator_id"], name: "by_better_together_geography_locatable_locations_creator"
    t.index ["locatable_id", "locatable_type", "location_id", "location_type"], name: "locatable_locations"
    t.index ["locatable_type", "locatable_id", "location_type"], name: "index_locatable_locations_on_locatable_and_location_type", unique: true
    t.index ["locatable_type", "locatable_id"], name: "locatable_location_by_locatable"
    t.index ["location_type", "location_id"], name: "locatable_location_by_location"
    t.index ["name"], name: "locatable_location_by_name"
  end

  create_table "better_together_geography_maps", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "creator_id"
    t.string "identifier", limit: 100, null: false
    t.string "locale", limit: 5, default: "en", null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.boolean "protected", default: false, null: false
    t.geography "center", limit: {srid: 4326, type: "st_point", geographic: true}
    t.integer "zoom", default: 13, null: false
    t.geography "viewport", limit: {srid: 4326, type: "st_polygon", geographic: true}
    t.jsonb "metadata", default: {}, null: false
    t.string "mappable_type"
    t.uuid "mappable_id"
    t.string "type", default: "BetterTogether::Geography::Map", null: false
    t.uuid "platform_id"
    t.index ["creator_id"], name: "by_better_together_geography_maps_creator"
    t.index ["identifier", "platform_id"], name: "idx_bt_geography_maps_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["locale"], name: "by_better_together_geography_maps_locale"
    t.index ["mappable_type", "mappable_id"], name: "index_better_together_geography_maps_on_mappable"
    t.index ["platform_id"], name: "index_better_together_geography_maps_on_platform_id"
    t.index ["privacy"], name: "by_better_together_geography_maps_privacy"
  end

  create_table "better_together_geography_place_versions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "place_type", null: false
    t.uuid "place_id", null: false
    t.string "name", null: false
    t.date "valid_from", null: false
    t.date "valid_to"
    t.geography "boundary", limit: {srid: 4326, type: "multi_polygon", geographic: true}
    t.decimal "area_km2", precision: 12, scale: 2
    t.string "authority", null: false
    t.string "source_url"
    t.string "source_sha256", limit: 64
    t.string "license"
    t.index ["boundary"], name: "by_geography_place_version_boundary", using: :gist
    t.index ["place_type", "place_id", "valid_from"], name: "by_geography_place_version_start", unique: true
  end

  create_table "better_together_geography_region_settlements", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "protected", default: false, null: false
    t.uuid "region_id"
    t.uuid "settlement_id"
    t.index ["region_id"], name: "bt_region_settlement_by_region"
    t.index ["settlement_id"], name: "bt_region_settlement_by_settlement"
  end

  create_table "better_together_geography_regions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.boolean "protected", default: false, null: false
    t.uuid "community_id", null: false
    t.uuid "country_id"
    t.uuid "state_id"
    t.string "type", default: "BetterTogether::Geography::Region", null: false
    t.string "privacy", limit: 50, default: "public", null: false
    t.index ["community_id"], name: "by_geography_region_community"
    t.index ["country_id"], name: "index_better_together_geography_regions_on_country_id"
    t.index ["identifier"], name: "index_better_together_geography_regions_on_identifier", unique: true
    t.index ["privacy"], name: "by_better_together_geography_regions_privacy"
    t.index ["state_id"], name: "index_better_together_geography_regions_on_state_id"
  end

  create_table "better_together_geography_settlement_identifiers", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "settlement_id", null: false
    t.string "scheme", limit: 50, null: false
    t.string "value", null: false
    t.index ["scheme", "value"], name: "by_geography_settlement_identifier_value", unique: true
    t.index ["settlement_id", "scheme"], name: "by_geography_settlement_identifier_scheme", unique: true
  end

  create_table "better_together_geography_settlement_statuses", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "settlement_id", null: false
    t.string "municipal_status", limit: 50, null: false
    t.string "name"
    t.date "valid_from"
    t.date "valid_to"
    t.string "authority", null: false
    t.string "source_url"
    t.string "license"
    t.index ["municipal_status"], name: "by_geography_settlement_municipal_status"
    t.index ["settlement_id", "valid_from"], name: "by_geography_settlement_status_dates"
  end

  create_table "better_together_geography_settlements", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.boolean "protected", default: false, null: false
    t.uuid "community_id", null: false
    t.uuid "country_id"
    t.uuid "state_id"
    t.string "privacy", limit: 50, default: "public", null: false
    t.index ["community_id"], name: "by_geography_settlement_community"
    t.index ["country_id"], name: "index_better_together_geography_settlements_on_country_id"
    t.index ["identifier"], name: "index_better_together_geography_settlements_on_identifier", unique: true
    t.index ["privacy"], name: "by_better_together_geography_settlements_privacy"
    t.index ["state_id"], name: "index_better_together_geography_settlements_on_state_id"
  end

  create_table "better_together_geography_spaces", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "creator_id"
    t.string "identifier", limit: 100, null: false
    t.float "elevation"
    t.float "latitude"
    t.float "longitude"
    t.jsonb "properties", default: {}
    t.jsonb "metadata", default: {}
    t.geography "boundary", limit: {srid: 4326, type: "multi_polygon", geographic: true}
    t.index ["boundary"], name: "index_better_together_geography_spaces_on_boundary", using: :gist
    t.index ["creator_id"], name: "by_better_together_geography_spaces_creator"
    t.index ["identifier"], name: "index_better_together_geography_spaces_on_identifier", unique: true
  end

  create_table "better_together_geography_states", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.string "iso_code", limit: 5, null: false
    t.boolean "protected", default: false, null: false
    t.uuid "community_id", null: false
    t.uuid "country_id"
    t.string "privacy", limit: 50, default: "public", null: false
    t.index ["community_id"], name: "by_geography_state_community"
    t.index ["country_id"], name: "index_better_together_geography_states_on_country_id"
    t.index ["identifier"], name: "index_better_together_geography_states_on_identifier", unique: true
    t.index ["iso_code"], name: "index_better_together_geography_states_on_iso_code", unique: true
    t.index ["privacy"], name: "by_better_together_geography_states_privacy"
  end

  create_table "better_together_identifications", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "active", null: false
    t.string "identity_type", null: false
    t.uuid "identity_id", null: false
    t.string "agent_type", null: false
    t.uuid "agent_id", null: false
    t.uuid "platform_id"
    t.index ["active", "agent_type", "agent_id"], name: "active_identification", unique: true
    t.index ["active"], name: "by_active_state"
    t.index ["agent_type", "agent_id"], name: "by_agent"
    t.index ["identity_type", "identity_id", "agent_type", "agent_id"], name: "unique_identification", unique: true
    t.index ["identity_type", "identity_id"], name: "by_identity"
    t.index ["platform_id"], name: "index_better_together_identifications_on_platform_id"
  end

  create_table "better_together_inbound_email_messages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "inbound_email_id"
    t.string "route_kind", null: false
    t.string "status", default: "received", null: false
    t.string "target_type"
    t.uuid "target_id"
    t.string "routed_record_type"
    t.uuid "routed_record_id"
    t.string "message_id", null: false
    t.string "sender_email", null: false
    t.string "sender_name"
    t.string "recipient_address", null: false
    t.string "recipient_local_part", null: false
    t.string "recipient_domain", null: false
    t.text "subject"
    t.text "body_plain"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "screening_state", default: "pending", null: false
    t.string "screening_verdict"
    t.text "content_screening_summary"
    t.text "content_security_records_json"
    t.index ["inbound_email_id"], name: "idx_on_inbound_email_id_e73eafb6f3"
    t.index ["message_id"], name: "index_better_together_inbound_email_messages_on_message_id"
    t.index ["platform_id"], name: "index_better_together_inbound_email_messages_on_platform_id"
    t.index ["route_kind", "status"], name: "idx_on_route_kind_status_e3f2c6d597"
    t.index ["routed_record_type", "routed_record_id"], name: "index_better_together_inbound_email_messages_on_routed_record"
    t.index ["screening_state"], name: "idx_on_screening_state_36bc8dcb50"
    t.index ["screening_verdict"], name: "idx_on_screening_verdict_62fce624ab"
    t.index ["target_type", "target_id"], name: "index_better_together_inbound_email_messages_on_target"
  end

  create_table "better_together_inbound_email_reply_tokens", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "token", null: false
    t.uuid "recipient_id", null: false
    t.string "repliable_type", null: false
    t.uuid "repliable_id", null: false
    t.uuid "platform_id"
    t.string "notification_type", null: false
    t.datetime "expires_at"
    t.datetime "consumed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["platform_id"], name: "idx_on_platform_id_8dc3b40c76"
    t.index ["recipient_id"], name: "idx_on_recipient_id_12218a66ab"
    t.index ["repliable_type", "repliable_id"], name: "index_better_together_inbound_email_reply_tokens_on_repliable"
    t.index ["token"], name: "index_better_together_inbound_email_reply_tokens_on_token", unique: true
  end

  create_table "better_together_infrastructure_building_connections", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "building_id", null: false
    t.string "connection_type", null: false
    t.uuid "connection_id", null: false
    t.integer "position", null: false
    t.boolean "primary_flag", default: false, null: false
    t.index ["building_id"], name: "bt_building_connections_building"
    t.index ["connection_id", "primary_flag"], name: "index_bt_building_connections_on_connection_id_and_primary", unique: true, where: "(primary_flag IS TRUE)"
    t.index ["connection_type", "connection_id"], name: "bt_building_connections_connection"
  end

  create_table "better_together_infrastructure_buildings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "type", default: "BetterTogether::Infrastructure::Building", null: false
    t.uuid "community_id", null: false
    t.uuid "creator_id"
    t.string "identifier", limit: 100, null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.integer "floors_count", default: 0, null: false
    t.integer "rooms_count", default: 0, null: false
    t.uuid "address_id"
    t.uuid "platform_id"
    t.index ["address_id"], name: "index_better_together_infrastructure_buildings_on_address_id"
    t.index ["community_id"], name: "by_better_together_infrastructure_buildings_community"
    t.index ["creator_id"], name: "by_better_together_infrastructure_buildings_creator"
    t.index ["identifier", "platform_id"], name: "idx_bt_infra_buildings_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_infrastructure_buildings_on_platform_id"
    t.index ["privacy"], name: "by_better_together_infrastructure_buildings_privacy"
  end

  create_table "better_together_infrastructure_floors", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "building_id"
    t.uuid "community_id", null: false
    t.uuid "creator_id"
    t.string "identifier", limit: 100, null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.integer "position", null: false
    t.integer "level", default: 0, null: false
    t.integer "rooms_count", default: 0, null: false
    t.uuid "platform_id"
    t.index ["building_id"], name: "index_better_together_infrastructure_floors_on_building_id"
    t.index ["community_id"], name: "by_better_together_infrastructure_floors_community"
    t.index ["creator_id"], name: "by_better_together_infrastructure_floors_creator"
    t.index ["identifier", "platform_id"], name: "idx_bt_infra_floors_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_infrastructure_floors_on_platform_id"
    t.index ["privacy"], name: "by_better_together_infrastructure_floors_privacy"
  end

  create_table "better_together_infrastructure_rooms", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "floor_id"
    t.uuid "community_id", null: false
    t.uuid "creator_id"
    t.string "identifier", limit: 100, null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.uuid "platform_id"
    t.index ["community_id"], name: "by_better_together_infrastructure_rooms_community"
    t.index ["creator_id"], name: "by_better_together_infrastructure_rooms_creator"
    t.index ["floor_id"], name: "index_better_together_infrastructure_rooms_on_floor_id"
    t.index ["identifier", "platform_id"], name: "idx_bt_infra_rooms_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_infrastructure_rooms_on_platform_id"
    t.index ["privacy"], name: "by_better_together_infrastructure_rooms_privacy"
  end

  create_table "better_together_invitations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "type", default: "BetterTogether::Invitation", null: false
    t.string "status", limit: 20, null: false
    t.datetime "valid_from", null: false
    t.datetime "valid_until"
    t.datetime "last_sent"
    t.datetime "accepted_at"
    t.string "locale", limit: 5, default: "en", null: false
    t.string "token", limit: 64, null: false
    t.string "invitable_type", null: false
    t.uuid "invitable_id", null: false
    t.string "inviter_type", null: false
    t.uuid "inviter_id", null: false
    t.string "invitee_type"
    t.uuid "invitee_id"
    t.string "invitee_email", null: false
    t.uuid "role_id"
    t.uuid "creator_id"
    t.uuid "platform_id"
    t.index ["creator_id"], name: "by_better_together_invitations_creator"
    t.index ["invitable_id", "status"], name: "invitations_on_invitable_id_and_status"
    t.index ["invitable_type", "invitable_id"], name: "by_invitable"
    t.index ["invitee_email", "invitable_id"], name: "invitations_on_invitee_email_and_invitable_id", unique: true
    t.index ["invitee_email"], name: "invitations_by_invitee_email"
    t.index ["invitee_email"], name: "pending_invites_on_invitee_email", where: "((status)::text = 'pending'::text)"
    t.index ["invitee_type", "invitee_id"], name: "by_invitee"
    t.index ["inviter_type", "inviter_id"], name: "by_inviter"
    t.index ["locale"], name: "by_better_together_invitations_locale"
    t.index ["platform_id"], name: "index_better_together_invitations_on_platform_id"
    t.index ["role_id"], name: "by_role"
    t.index ["status"], name: "by_status"
    t.index ["token"], name: "invitations_by_token", unique: true
    t.index ["valid_from"], name: "by_valid_from"
    t.index ["valid_until"], name: "by_valid_until"
  end

  create_table "better_together_joatu_agreements", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "offer_id", null: false
    t.uuid "request_id", null: false
    t.text "terms"
    t.string "value"
    t.string "status", default: "pending", null: false
    t.string "privacy", default: "private", null: false
    t.uuid "platform_id"
    t.index ["offer_id", "request_id"], name: "bt_joatu_agreements_unique_offer_request", unique: true
    t.index ["offer_id"], name: "bt_joatu_agreements_by_offer"
    t.index ["offer_id"], name: "bt_joatu_agreements_one_accepted_per_offer", unique: true, where: "((status)::text = 'accepted'::text)"
    t.index ["platform_id"], name: "index_better_together_joatu_agreements_on_platform_id"
    t.index ["privacy"], name: "index_better_together_joatu_agreements_on_privacy"
    t.index ["request_id"], name: "bt_joatu_agreements_by_request"
    t.index ["request_id"], name: "bt_joatu_agreements_one_accepted_per_request", unique: true, where: "((status)::text = 'accepted'::text)"
  end

  create_table "better_together_joatu_offers", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "creator_id"
    t.string "status", default: "open", null: false
    t.string "target_type"
    t.uuid "target_id"
    t.string "urgency", default: "normal", null: false
    t.uuid "address_id"
    t.string "privacy", default: "private", null: false
    t.uuid "platform_id"
    t.index ["address_id"], name: "index_better_together_joatu_offers_on_address_id"
    t.index ["creator_id"], name: "by_better_together_joatu_offers_creator"
    t.index ["platform_id"], name: "index_better_together_joatu_offers_on_platform_id"
    t.index ["privacy"], name: "index_better_together_joatu_offers_on_privacy"
    t.index ["target_type", "target_id"], name: "bt_joatu_offers_on_target"
  end

  create_table "better_together_joatu_requests", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "creator_id"
    t.string "status", default: "open", null: false
    t.string "target_type"
    t.uuid "target_id"
    t.string "urgency", default: "normal", null: false
    t.uuid "address_id"
    t.string "type", default: "BetterTogether::Joatu::Request", null: false
    t.string "requestor_name"
    t.string "requestor_email"
    t.string "referral_source"
    t.string "privacy", default: "private", null: false
    t.uuid "platform_id"
    t.index ["address_id"], name: "index_better_together_joatu_requests_on_address_id"
    t.index ["creator_id"], name: "by_better_together_joatu_requests_creator"
    t.index ["platform_id"], name: "index_better_together_joatu_requests_on_platform_id"
    t.index ["privacy"], name: "index_better_together_joatu_requests_on_privacy"
    t.index ["requestor_email"], name: "index_bt_joatu_requests_on_requestor_email"
    t.index ["target_type", "target_id"], name: "bt_joatu_requests_on_target"
    t.index ["type"], name: "index_better_together_joatu_requests_on_type"
  end

  create_table "better_together_joatu_response_links", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "source_type", null: false
    t.uuid "source_id", null: false
    t.string "response_type", null: false
    t.uuid "response_id", null: false
    t.uuid "creator_id"
    t.uuid "platform_id"
    t.index ["creator_id"], name: "by_better_together_joatu_response_links_creator"
    t.index ["platform_id"], name: "index_better_together_joatu_response_links_on_platform_id"
    t.index ["response_type", "response_id"], name: "bt_joatu_response_links_by_response"
    t.index ["source_type", "source_id", "response_type", "response_id"], name: "bt_joatu_response_links_unique_pair", unique: true
    t.index ["source_type", "source_id"], name: "bt_joatu_response_links_by_source"
  end

  create_table "better_together_jwt_denylists", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "jti"
    t.datetime "exp"
    t.uuid "platform_id"
    t.index ["jti"], name: "index_better_together_jwt_denylists_on_jti"
    t.index ["platform_id"], name: "index_better_together_jwt_denylists_on_platform_id"
  end

  create_table "better_together_membership_events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "membership_type", null: false
    t.uuid "membership_id", null: false
    t.string "joinable_type", null: false
    t.uuid "joinable_id", null: false
    t.uuid "member_id", null: false
    t.uuid "actor_id"
    t.uuid "platform_id"
    t.string "event_type", null: false
    t.string "from_status"
    t.string "to_status"
    t.uuid "from_role_id"
    t.uuid "to_role_id"
    t.string "reason"
    t.jsonb "metadata", default: {}, null: false
    t.index ["actor_id"], name: "index_bt_membership_events_on_actor"
    t.index ["joinable_type", "joinable_id", "created_at"], name: "index_bt_membership_events_on_joinable"
    t.index ["member_id"], name: "index_bt_membership_events_on_member"
    t.index ["membership_type", "membership_id", "created_at"], name: "index_bt_membership_events_on_membership"
    t.index ["platform_id"], name: "index_bt_membership_events_on_platform"
  end

  create_table "better_together_message_requests", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "sender_id", null: false
    t.uuid "recipient_id", null: false
    t.uuid "platform_id", null: false
    t.text "note", null: false
    t.string "status", default: "pending", null: false
    t.datetime "responded_at"
    t.index ["platform_id"], name: "idx_bt_message_requests_platform"
    t.index ["recipient_id"], name: "idx_bt_message_requests_recipient"
    t.index ["sender_id", "recipient_id", "platform_id"], name: "idx_bt_message_requests_sender_recipient_platform"
    t.index ["sender_id"], name: "idx_bt_message_requests_sender"
  end

  create_table "better_together_messages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "content"
    t.uuid "sender_id", null: false
    t.uuid "conversation_id", null: false
    t.uuid "platform_id"
    t.index ["conversation_id"], name: "index_better_together_messages_on_conversation_id"
    t.index ["platform_id"], name: "index_better_together_messages_on_platform_id"
    t.index ["sender_id"], name: "index_better_together_messages_on_sender_id"
  end

  create_table "better_together_metrics_billing_reports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "creator_id"
    t.jsonb "filters", default: {}, null: false
    t.string "file_format", default: "csv", null: false
    t.jsonb "report_data", default: {}, null: false
    t.index ["creator_id"], name: "idx_bt_metrics_billing_reports_creator"
    t.index ["platform_id"], name: "idx_bt_metrics_billing_reports_platform"
  end

  create_table "better_together_metrics_downloads", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "locale", limit: 5, default: "en", null: false
    t.string "downloadable_type"
    t.uuid "downloadable_id"
    t.string "file_name", null: false
    t.string "file_type", null: false
    t.bigint "file_size", null: false
    t.datetime "downloaded_at", null: false
    t.uuid "platform_id", null: false
    t.boolean "logged_in", default: false, null: false
    t.index ["downloadable_type", "downloadable_id"], name: "index_better_together_metrics_downloads_on_downloadable"
    t.index ["locale"], name: "by_better_together_metrics_downloads_locale"
    t.index ["platform_id"], name: "index_better_together_metrics_downloads_on_platform_id"
  end

  create_table "better_together_metrics_link_checker_reports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "filters", default: {}, null: false
    t.string "file_format", default: "csv", null: false
    t.jsonb "report_data", default: {}, null: false
    t.uuid "creator_id"
    t.uuid "platform_id", null: false
    t.index ["creator_id"], name: "idx_on_creator_id_3aa0e6962a"
    t.index ["filters"], name: "index_better_together_metrics_link_checker_reports_on_filters", using: :gin
    t.index ["platform_id"], name: "idx_on_platform_id_0b6da11eec"
  end

  create_table "better_together_metrics_link_click_reports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "filters", default: {}, null: false
    t.boolean "sort_by_total_clicks", default: false, null: false
    t.string "file_format", default: "csv", null: false
    t.jsonb "report_data", default: {}, null: false
    t.uuid "creator_id"
    t.uuid "platform_id", null: false
    t.index ["creator_id"], name: "index_better_together_metrics_link_click_reports_on_creator_id"
    t.index ["filters"], name: "index_better_together_metrics_link_click_reports_on_filters", using: :gin
    t.index ["platform_id"], name: "idx_on_platform_id_83bad64dcb"
  end

  create_table "better_together_metrics_link_clicks", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "url", null: false
    t.string "page_url", null: false
    t.string "locale", null: false
    t.boolean "internal", default: true
    t.datetime "clicked_at", null: false
    t.uuid "platform_id", null: false
    t.boolean "logged_in", default: false, null: false
    t.index ["platform_id"], name: "index_better_together_metrics_link_clicks_on_platform_id"
  end

  create_table "better_together_metrics_page_view_reports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "filters", default: {}, null: false
    t.boolean "sort_by_total_views", default: false, null: false
    t.string "file_format", default: "csv", null: false
    t.jsonb "report_data", default: {}, null: false
    t.uuid "creator_id"
    t.uuid "platform_id", null: false
    t.index ["creator_id"], name: "index_better_together_metrics_page_view_reports_on_creator_id"
    t.index ["filters"], name: "index_better_together_metrics_page_view_reports_on_filters", using: :gin
    t.index ["platform_id"], name: "index_better_together_metrics_page_view_reports_on_platform_id"
  end

  create_table "better_together_metrics_page_views", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "locale", limit: 5, default: "en", null: false
    t.string "pageable_type"
    t.uuid "pageable_id"
    t.datetime "viewed_at", null: false
    t.string "page_url"
    t.uuid "platform_id", null: false
    t.boolean "logged_in", default: false, null: false
    t.index ["locale"], name: "by_better_together_metrics_page_views_locale"
    t.index ["pageable_type", "pageable_id"], name: "index_better_together_metrics_page_views_on_pageable"
    t.index ["platform_id"], name: "index_better_together_metrics_page_views_on_platform_id"
  end

  create_table "better_together_metrics_rich_text_links", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "link_id"
    t.uuid "rich_text_id"
    t.string "rich_text_record_type"
    t.uuid "rich_text_record_id"
    t.integer "position", null: false
    t.string "locale", limit: 5, default: "en", null: false
    t.uuid "platform_id", null: false
    t.index ["link_id"], name: "index_better_together_metrics_rich_text_links_on_link_id"
    t.index ["locale"], name: "by_better_together_metrics_rich_text_links_locale"
    t.index ["platform_id"], name: "index_better_together_metrics_rich_text_links_on_platform_id"
    t.index ["rich_text_id", "position", "locale"], name: "idx_on_rich_text_id_position_locale_c1fef53b33", unique: true
    t.index ["rich_text_id"], name: "index_better_together_metrics_rich_text_links_on_rich_text_id"
    t.index ["rich_text_record_type", "rich_text_record_id"], name: "by_rich_text_link_record"
  end

  create_table "better_together_metrics_search_queries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "locale", limit: 5, default: "en", null: false
    t.string "query", null: false
    t.integer "results_count", null: false
    t.datetime "searched_at", null: false
    t.uuid "platform_id", null: false
    t.boolean "logged_in", default: false, null: false
    t.index ["locale"], name: "by_better_together_metrics_search_queries_locale"
    t.index ["platform_id"], name: "index_better_together_metrics_search_queries_on_platform_id"
  end

  create_table "better_together_metrics_shares", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "locale", limit: 5, default: "en", null: false
    t.string "platform_name", null: false
    t.string "url", null: false
    t.datetime "shared_at", null: false
    t.string "shareable_type"
    t.uuid "shareable_id"
    t.uuid "platform_id", null: false
    t.boolean "logged_in", default: false, null: false
    t.index ["locale"], name: "by_better_together_metrics_shares_locale"
    t.index ["platform_id"], name: "index_better_together_metrics_shares_on_platform_id"
    t.index ["platform_name", "url"], name: "index_better_together_metrics_shares_on_platform_name_and_url"
    t.index ["shareable_type", "shareable_id"], name: "index_better_together_metrics_shares_on_shareable"
  end

  create_table "better_together_metrics_short_link_visits", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "short_link_id", null: false
    t.string "referrer", limit: 2048
    t.string "user_agent_string", limit: 255
    t.string "remote_addr", limit: 45
    t.datetime "visited_at", null: false
    t.boolean "logged_in", default: false, null: false
    t.boolean "potential_bot", default: false, null: false
    t.uuid "platform_id", null: false
    t.index ["platform_id"], name: "index_bt_metrics_short_link_visits_on_platform_id"
    t.index ["short_link_id"], name: "index_bt_metrics_short_link_visits_on_short_link_id"
  end

  create_table "better_together_metrics_user_account_reports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "filters", default: {}, null: false
    t.string "file_format", default: "csv", null: false
    t.jsonb "report_data", default: {}, null: false
    t.uuid "creator_id"
    t.uuid "platform_id", null: false
    t.index ["creator_id"], name: "idx_on_creator_id_008b4bf925"
    t.index ["filters"], name: "index_better_together_metrics_user_account_reports_on_filters", using: :gin
    t.index ["platform_id"], name: "idx_on_platform_id_119e41a660"
  end

  create_table "better_together_navigation_areas", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.boolean "protected", default: false, null: false
    t.boolean "visible", default: true, null: false
    t.string "name"
    t.string "style"
    t.string "navigable_type"
    t.bigint "navigable_id"
    t.uuid "platform_id"
    t.index ["identifier", "platform_id"], name: "idx_bt_nav_areas_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["navigable_type", "navigable_id"], name: "by_navigable"
    t.index ["platform_id"], name: "index_better_together_navigation_areas_on_platform_id"
  end

  create_table "better_together_navigation_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.integer "position", null: false
    t.boolean "protected", default: false, null: false
    t.boolean "visible", default: true, null: false
    t.uuid "navigation_area_id", null: false
    t.uuid "parent_id"
    t.string "url"
    t.string "icon"
    t.string "item_type", null: false
    t.string "linkable_type"
    t.uuid "linkable_id"
    t.string "route_name"
    t.integer "children_count", default: 0, null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.string "permission_identifier"
    t.string "visibility_strategy", default: "authenticated", null: false
    t.uuid "platform_id"
    t.index ["identifier", "platform_id"], name: "idx_bt_nav_items_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["linkable_type", "linkable_id"], name: "by_linkable"
    t.index ["navigation_area_id", "parent_id", "position"], name: "navigation_items_area_position", unique: true
    t.index ["navigation_area_id"], name: "index_better_together_navigation_items_on_navigation_area_id"
    t.index ["parent_id"], name: "by_nav_item_parent"
    t.index ["permission_identifier"], name: "idx_on_permission_identifier_4e60fbe7ba"
    t.index ["platform_id"], name: "index_better_together_navigation_items_on_platform_id"
    t.index ["privacy"], name: "by_better_together_navigation_items_privacy"
    t.index ["visibility_strategy"], name: "index_better_together_navigation_items_on_visibility_strategy"
  end

  create_table "better_together_oauth_access_grants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "resource_owner_id", null: false
    t.uuid "application_id", null: false
    t.string "token", null: false
    t.integer "expires_in", null: false
    t.text "redirect_uri", null: false
    t.string "scopes", default: "", null: false
    t.datetime "revoked_at"
    t.uuid "platform_id"
    t.index ["application_id"], name: "index_bt_oauth_grants_on_application_id"
    t.index ["platform_id"], name: "index_better_together_oauth_access_grants_on_platform_id"
    t.index ["resource_owner_id"], name: "index_bt_oauth_grants_on_resource_owner_id"
    t.index ["token"], name: "index_bt_oauth_grants_on_token", unique: true
  end

  create_table "better_together_oauth_access_tokens", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "resource_owner_id"
    t.uuid "application_id"
    t.string "token", null: false
    t.string "refresh_token"
    t.integer "expires_in"
    t.string "scopes", default: "", null: false
    t.datetime "revoked_at"
    t.string "previous_refresh_token", default: "", null: false
    t.uuid "platform_id"
    t.index ["application_id"], name: "index_bt_oauth_tokens_on_application_id"
    t.index ["platform_id"], name: "index_better_together_oauth_access_tokens_on_platform_id"
    t.index ["refresh_token"], name: "index_bt_oauth_tokens_on_refresh_token", unique: true
    t.index ["resource_owner_id"], name: "index_bt_oauth_tokens_on_resource_owner_id"
    t.index ["token"], name: "index_bt_oauth_tokens_on_token", unique: true
  end

  create_table "better_together_oauth_applications", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name", null: false
    t.string "uid", null: false
    t.string "secret", null: false
    t.text "redirect_uri"
    t.string "scopes", default: "", null: false
    t.boolean "confidential", default: true, null: false
    t.uuid "owner_id"
    t.uuid "platform_id"
    t.uuid "robot_id"
    t.uuid "community_id"
    t.datetime "last_used_at"
    t.datetime "rotated_at"
    t.index ["community_id"], name: "index_better_together_oauth_applications_on_community_id"
    t.index ["owner_id"], name: "index_bt_oauth_apps_on_owner_id"
    t.index ["platform_id"], name: "index_better_together_oauth_applications_on_platform_id"
    t.index ["robot_id"], name: "index_better_together_oauth_applications_on_robot_id"
    t.index ["uid"], name: "index_bt_oauth_apps_on_uid", unique: true
  end

  create_table "better_together_pages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.boolean "protected", default: false, null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.text "meta_description"
    t.string "keywords"
    t.datetime "published_at"
    t.string "layout"
    t.string "template"
    t.uuid "sidebar_nav_id"
    t.uuid "creator_id"
    t.uuid "community_id"
    t.jsonb "display_settings", default: {}, null: false
    t.uuid "platform_id", null: false
    t.string "source_id"
    t.datetime "source_updated_at"
    t.datetime "last_synced_at"
    t.string "federation_visibility", limit: 50, default: "platform_default", null: false
    t.index ["community_id"], name: "by_better_together_pages_community"
    t.index ["creator_id"], name: "index_better_together_pages_on_creator_id"
    t.index ["federation_visibility"], name: "by_better_together_pages_federation_visibility"
    t.index ["identifier", "platform_id"], name: "idx_bt_pages_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id", "source_id"], name: "index_bt_pages_on_platform_and_source_id", unique: true, where: "(source_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_pages_on_platform_id"
    t.index ["privacy"], name: "by_better_together_pages_privacy"
    t.index ["published_at"], name: "by_page_publication_date"
    t.index ["sidebar_nav_id"], name: "by_page_sidebar_nav"
  end

  create_table "better_together_people", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.uuid "community_id", null: false
    t.jsonb "preferences", default: {}, null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.jsonb "notification_preferences", default: {}, null: false
    t.datetime "deleted_at"
    t.datetime "anonymized_at"
    t.uuid "platform_id"
    t.index ["community_id"], name: "by_person_community"
    t.index ["identifier", "platform_id"], name: "idx_bt_people_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_people_on_platform_id"
    t.index ["privacy"], name: "by_better_together_people_privacy"
  end

  create_table "better_together_person_access_grants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "person_link_id", null: false
    t.uuid "grantor_person_id", null: false
    t.uuid "grantee_person_id"
    t.string "status", default: "pending", null: false
    t.text "remote_grantee_identifier"
    t.text "remote_grantee_name"
    t.datetime "accepted_at"
    t.datetime "revoked_at"
    t.datetime "expires_at"
    t.jsonb "settings", default: {}, null: false
    t.string "sync_cursor"
    t.index ["expires_at"], name: "index_bt_person_access_grants_on_expires_at"
    t.index ["grantee_person_id"], name: "idx_on_grantee_person_id_ecbd23756c"
    t.index ["grantor_person_id"], name: "idx_on_grantor_person_id_f154f48033"
    t.index ["person_link_id", "grantor_person_id", "grantee_person_id"], name: "index_bt_person_access_grants_local_grantee_unique", unique: true, where: "(grantee_person_id IS NOT NULL)"
    t.index ["person_link_id", "grantor_person_id", "remote_grantee_identifier"], name: "index_bt_person_access_grants_remote_grantee_unique", unique: true, where: "(grantee_person_id IS NULL)"
    t.index ["person_link_id"], name: "index_better_together_person_access_grants_on_person_link_id"
    t.index ["revoked_at"], name: "index_bt_person_access_grants_on_revoked_at"
    t.index ["status"], name: "index_better_together_person_access_grants_on_status"
  end

  create_table "better_together_person_blocks", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "blocker_id", null: false
    t.uuid "blocked_id", null: false
    t.uuid "platform_id"
    t.index ["blocked_id"], name: "index_better_together_person_blocks_on_blocked_id"
    t.index ["blocker_id", "blocked_id", "platform_id"], name: "idx_on_blocker_id_blocked_id_platform_id_402a3638b4", unique: true
    t.index ["blocker_id"], name: "index_better_together_person_blocks_on_blocker_id"
  end

  create_table "better_together_person_checklist_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "person_id", null: false
    t.uuid "checklist_id", null: false
    t.uuid "checklist_item_id", null: false
    t.datetime "completed_at"
    t.text "notes"
    t.uuid "platform_id"
    t.index ["checklist_id"], name: "bt_person_checklist_items_on_checklist"
    t.index ["checklist_item_id"], name: "bt_person_checklist_items_on_checklist_item"
    t.index ["completed_at"], name: "index_better_together_person_checklist_items_on_completed_at"
    t.index ["person_id", "checklist_item_id"], name: "bt_person_checklist_items_on_person_and_checklist_item", unique: true
    t.index ["person_id"], name: "bt_person_checklist_items_on_person"
    t.index ["person_id"], name: "bt_person_checklist_items_uncompleted_on_person_id", where: "(completed_at IS NULL)"
    t.index ["platform_id"], name: "index_better_together_person_checklist_items_on_platform_id"
  end

  create_table "better_together_person_community_memberships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "member_id", null: false
    t.uuid "joinable_id", null: false
    t.uuid "role_id", null: false
    t.string "status", default: "pending", null: false
    t.uuid "platform_id"
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.string "ended_reason"
    t.string "source", default: "direct", null: false
    t.index ["ends_at"], name: "index_better_together_person_community_memberships_on_ends_at"
    t.index ["joinable_id", "member_id", "role_id", "starts_at"], name: "unique_person_community_membership_member_role_start", unique: true, nulls_not_distinct: true, where: "((status)::text <> 'ended'::text)"
    t.index ["joinable_id"], name: "person_community_membership_by_joinable"
    t.index ["member_id"], name: "person_community_membership_by_member"
    t.index ["platform_id"], name: "idx_on_platform_id_5fd57e5d06"
    t.index ["role_id"], name: "person_community_membership_by_role"
    t.index ["status"], name: "index_better_together_person_community_memberships_on_status"
  end

  create_table "better_together_person_data_exports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "person_id", null: false
    t.string "status", default: "pending", null: false
    t.string "format", default: "json", null: false
    t.datetime "requested_at", null: false
    t.datetime "started_at"
    t.datetime "completed_at"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.index ["person_id", "requested_at"], name: "idx_bt_person_data_exports_person_requested"
    t.index ["person_id"], name: "index_better_together_person_data_exports_on_person_id"
    t.index ["platform_id"], name: "index_better_together_person_data_exports_on_platform_id"
  end

  create_table "better_together_person_deletion_requests", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "person_id", null: false
    t.uuid "reviewed_by_id"
    t.string "status", default: "pending", null: false
    t.datetime "requested_at", null: false
    t.datetime "resolved_at"
    t.text "requested_reason"
    t.text "reviewer_notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.index ["person_id", "status"], name: "idx_bt_person_deletion_requests_person_status"
    t.index ["person_id"], name: "idx_bt_person_deletion_requests_one_pending_per_person", unique: true, where: "((status)::text = 'pending'::text)"
    t.index ["person_id"], name: "index_better_together_person_deletion_requests_on_person_id"
    t.index ["platform_id"], name: "index_better_together_person_deletion_requests_on_platform_id"
    t.index ["reviewed_by_id"], name: "idx_on_reviewed_by_id_386225301f"
  end

  create_table "better_together_person_linked_seeds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "person_access_grant_id", null: false
    t.uuid "recipient_person_id", null: false
    t.uuid "source_platform_id", null: false
    t.string "identifier", null: false
    t.string "source_record_type", null: false
    t.string "source_record_id", null: false
    t.string "seed_type", null: false
    t.string "version", null: false
    t.string "privacy", default: "private", null: false
    t.text "payload", null: false
    t.datetime "source_updated_at"
    t.datetime "last_synced_at"
    t.jsonb "metadata", default: {}, null: false
    t.index ["person_access_grant_id", "identifier"], name: "index_bt_person_linked_seeds_on_grant_and_identifier", unique: true
    t.index ["person_access_grant_id"], name: "idx_on_person_access_grant_id_07fe8e7660"
    t.index ["recipient_person_id"], name: "idx_on_recipient_person_id_aa2fd4f94b"
    t.index ["recipient_person_id"], name: "index_bt_person_linked_seeds_on_recipient_person_id"
    t.index ["source_platform_id"], name: "idx_on_source_platform_id_6333ed1d9c"
    t.index ["source_platform_id"], name: "index_bt_person_linked_seeds_on_source_platform_id"
  end

  create_table "better_together_person_links", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_connection_id", null: false
    t.uuid "source_person_id", null: false
    t.uuid "target_person_id"
    t.string "status", default: "pending", null: false
    t.text "remote_target_identifier"
    t.text "remote_target_name"
    t.datetime "verified_at"
    t.datetime "revoked_at"
    t.jsonb "settings", default: {}, null: false
    t.index ["platform_connection_id", "source_person_id", "remote_target_identifier"], name: "index_bt_person_links_remote_target_unique", unique: true, where: "(target_person_id IS NULL)"
    t.index ["platform_connection_id", "source_person_id", "target_person_id"], name: "index_bt_person_links_local_target_unique", unique: true, where: "(target_person_id IS NOT NULL)"
    t.index ["platform_connection_id"], name: "index_better_together_person_links_on_platform_connection_id"
    t.index ["revoked_at"], name: "index_bt_person_links_on_revoked_at"
    t.index ["source_person_id"], name: "index_better_together_person_links_on_source_person_id"
    t.index ["status"], name: "index_better_together_person_links_on_status"
    t.index ["target_person_id"], name: "index_better_together_person_links_on_target_person_id"
  end

  create_table "better_together_person_messaging_grants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "grantor_id", null: false
    t.uuid "grantee_id", null: false
    t.uuid "platform_id", null: false
    t.index ["grantee_id"], name: "idx_bt_messaging_grants_grantee"
    t.index ["grantor_id", "grantee_id", "platform_id"], name: "idx_bt_messaging_grants_grantor_grantee_platform", unique: true
  end

  create_table "better_together_person_platform_integrations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "provider", limit: 50, default: "", null: false
    t.string "uid", limit: 255, default: "", null: false
    t.string "name"
    t.string "handle"
    t.string "profile_url"
    t.string "image_url"
    t.string "access_token"
    t.string "access_token_secret"
    t.string "refresh_token"
    t.datetime "expires_at"
    t.jsonb "auth"
    t.uuid "person_id"
    t.uuid "platform_id"
    t.uuid "user_id"
    t.uuid "local_platform_id"
    t.index ["local_platform_id"], name: "idx_on_local_platform_id_3d4656d5f0"
    t.index ["person_id"], name: "bt_person_platform_conections_by_person"
    t.index ["platform_id"], name: "bt_person_platform_conections_by_platform"
    t.index ["provider", "platform_id", "uid", "local_platform_id"], name: "idx_bt_ppi_provider_platform_uid_local", unique: true
    t.index ["user_id"], name: "bt_person_platform_conections_by_user"
  end

  create_table "better_together_person_platform_memberships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "member_id", null: false
    t.uuid "joinable_id", null: false
    t.uuid "role_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.string "ended_reason"
    t.string "source", default: "direct", null: false
    t.index ["ends_at"], name: "index_better_together_person_platform_memberships_on_ends_at"
    t.index ["joinable_id", "member_id", "role_id", "starts_at"], name: "unique_person_platform_membership_member_role_start", unique: true, nulls_not_distinct: true, where: "((status)::text <> 'ended'::text)"
    t.index ["joinable_id"], name: "person_platform_membership_by_joinable"
    t.index ["member_id"], name: "person_platform_membership_by_member"
    t.index ["role_id"], name: "person_platform_membership_by_role"
    t.index ["status"], name: "index_better_together_person_platform_memberships_on_status"
  end

  create_table "better_together_person_purge_audits", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "person_id"
    t.uuid "person_deletion_request_id"
    t.uuid "reviewed_by_id"
    t.string "status", default: "running", null: false
    t.string "user_email_snapshot"
    t.string "person_identifier_snapshot"
    t.string "person_name_snapshot"
    t.text "requested_reason_snapshot"
    t.text "reviewer_notes_snapshot"
    t.jsonb "inventory_snapshot", default: {}, null: false
    t.jsonb "execution_snapshot", default: {}, null: false
    t.text "error_message"
    t.datetime "requested_at"
    t.datetime "reviewed_at"
    t.datetime "started_at"
    t.datetime "completed_at"
    t.datetime "failed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id"
    t.index ["person_deletion_request_id"], name: "idx_on_person_deletion_request_id_7f6f7a45bb"
    t.index ["person_id"], name: "index_better_together_person_purge_audits_on_person_id"
    t.index ["platform_id"], name: "index_better_together_person_purge_audits_on_platform_id"
    t.index ["requested_at"], name: "index_better_together_person_purge_audits_on_requested_at"
    t.index ["reviewed_by_id"], name: "index_better_together_person_purge_audits_on_reviewed_by_id"
    t.index ["status"], name: "index_better_together_person_purge_audits_on_status"
  end

  create_table "better_together_phone_numbers", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "number", null: false
    t.string "label", null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.uuid "contact_detail_id", null: false
    t.boolean "primary_flag", default: false, null: false
    t.uuid "platform_id"
    t.index ["contact_detail_id", "primary_flag"], name: "index_bt_phone_numbers_on_contact_detail_id_and_primary", unique: true, where: "(primary_flag IS TRUE)"
    t.index ["contact_detail_id"], name: "index_better_together_phone_numbers_on_contact_detail_id"
    t.index ["platform_id"], name: "index_better_together_phone_numbers_on_platform_id"
    t.index ["privacy"], name: "by_better_together_phone_numbers_privacy"
  end

  create_table "better_together_places", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "community_id", null: false
    t.uuid "creator_id"
    t.string "identifier", limit: 100, null: false
    t.uuid "space_id", null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.uuid "platform_id"
    t.index ["community_id"], name: "by_better_together_places_community"
    t.index ["creator_id"], name: "by_better_together_places_creator"
    t.index ["identifier", "platform_id"], name: "idx_bt_places_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_places_on_platform_id"
    t.index ["privacy"], name: "by_better_together_places_privacy"
    t.index ["space_id"], name: "index_better_together_places_on_space_id"
  end

  create_table "better_together_platform_associations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "operator_platform_id", null: false
    t.uuid "managed_platform_id", null: false
    t.uuid "delegated_from_id"
    t.uuid "requested_by_id"
    t.uuid "accepted_by_id"
    t.uuid "status_changed_by_id"
    t.string "status", default: "requested", null: false
    t.string "relation", default: "manages", null: false
    t.string "transport", default: "direct", null: false
    t.jsonb "granted_scopes", default: [], null: false
    t.datetime "expires_at"
    t.datetime "accepted_at"
    t.datetime "status_changed_at"
    t.index ["accepted_by_id"], name: "idx_bt_plat_assoc_accepted_by"
    t.index ["delegated_from_id"], name: "idx_bt_plat_assoc_parent"
    t.index ["managed_platform_id"], name: "idx_bt_plat_assoc_managed"
    t.index ["operator_platform_id", "managed_platform_id", "relation"], name: "idx_bt_plat_assoc_edge", unique: true
    t.index ["operator_platform_id"], name: "idx_bt_plat_assoc_operator"
    t.index ["requested_by_id"], name: "idx_bt_plat_assoc_requested_by"
    t.index ["status"], name: "idx_bt_plat_assoc_status"
    t.index ["status_changed_by_id"], name: "idx_bt_plat_assoc_changed_by"
  end

  create_table "better_together_platform_connections", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "source_platform_id"
    t.uuid "target_platform_id"
    t.string "status", default: "pending", null: false
    t.string "connection_kind", default: "peer", null: false
    t.boolean "content_sharing_enabled", default: false, null: false
    t.boolean "federation_auth_enabled", default: false, null: false
    t.jsonb "settings", default: {}, null: false
    t.string "oauth_client_id"
    t.text "oauth_client_secret_ciphertext"
    t.text "oauth_client_secret"
    t.string "oauth_client_secret_digest"
    t.string "noise_public_key"
    t.boolean "routing_allowed", default: true, null: false
    t.index ["connection_kind"], name: "index_better_together_platform_connections_on_connection_kind"
    t.index ["noise_public_key"], name: "index_bt_platform_connections_on_noise_public_key", unique: true, where: "(noise_public_key IS NOT NULL)"
    t.index ["oauth_client_id"], name: "index_bt_platform_connections_on_oauth_client_id", unique: true
    t.index ["source_platform_id", "target_platform_id"], name: "index_bt_platform_connections_on_source_and_target", unique: true
    t.index ["source_platform_id"], name: "idx_on_source_platform_id_bed3ccb00c"
    t.index ["status"], name: "index_better_together_platform_connections_on_status"
    t.index ["target_platform_id"], name: "idx_on_target_platform_id_24cfb3a8bf"
  end

  create_table "better_together_platform_deletion_requests", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "platform_id", null: false
    t.uuid "requested_by_id", null: false
    t.uuid "reviewed_by_id"
    t.string "status", default: "pending", null: false
    t.datetime "requested_at", null: false
    t.datetime "resolved_at"
    t.text "requested_reason"
    t.text "reviewer_notes"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["platform_id"], name: "idx_bt_platform_deletion_requests_pending", unique: true, where: "((status)::text = 'pending'::text)"
    t.index ["platform_id"], name: "idx_bt_platform_deletion_requests_platform"
    t.index ["requested_by_id"], name: "idx_bt_platform_deletion_requests_requester"
    t.index ["reviewed_by_id"], name: "idx_bt_platform_deletion_requests_reviewer"
  end

  create_table "better_together_platform_domains", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "hostname", null: false
    t.boolean "active", default: true, null: false
    t.boolean "primary_flag", default: false, null: false
    t.boolean "share_domain", default: false, null: false
    t.index "lower((hostname)::text)", name: "index_better_together_platform_domains_on_lower_hostname", unique: true
    t.index ["platform_id", "primary_flag"], name: "index_better_together_platform_domains_on_primary_flag", unique: true, where: "(primary_flag IS TRUE)"
    t.index ["platform_id", "share_domain"], name: "index_better_together_platform_domains_on_share_domain", unique: true, where: "(share_domain IS TRUE)"
    t.index ["platform_id"], name: "index_better_together_platform_domains_on_platform_id"
  end

  create_table "better_together_platform_identity_provider_domains", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_identity_provider_id"
    t.uuid "platform_domain_id"
    t.index ["platform_domain_id"], name: "idx_bt_idp_domains_on_domain_id"
    t.index ["platform_identity_provider_id", "platform_domain_id"], name: "idx_bt_idp_domains_unique", unique: true
    t.index ["platform_identity_provider_id"], name: "idx_bt_idp_domains_on_idp_id"
  end

  create_table "better_together_platform_identity_providers", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id"
    t.uuid "provider_platform_id"
    t.string "strategy", null: false
    t.boolean "enabled", default: true, null: false
    t.string "client_id"
    t.text "client_secret"
    t.string "scopes"
    t.jsonb "options", default: {}, null: false
    t.integer "position", default: 0, null: false
    t.index ["platform_id", "provider_platform_id"], name: "idx_bt_platform_idps_unique", unique: true
    t.index ["platform_id"], name: "idx_bt_platform_idps_on_platform_id"
    t.index ["provider_platform_id"], name: "idx_bt_platform_idps_on_provider_platform_id"
  end

  create_table "better_together_platform_invitations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "community_role_id", null: false
    t.string "invitee_email"
    t.uuid "invitable_id", null: false
    t.uuid "invitee_id"
    t.uuid "inviter_id", null: false
    t.uuid "platform_role_id"
    t.string "status", limit: 20, null: false
    t.string "locale", limit: 5, default: "en", null: false
    t.string "token", limit: 64, null: false
    t.datetime "valid_from", null: false
    t.datetime "valid_until"
    t.datetime "last_sent"
    t.datetime "accepted_at"
    t.string "type", default: "BetterTogether::PlatformInvitation", null: false
    t.integer "session_duration_mins", default: 30, null: false
    t.index ["community_role_id"], name: "platform_invitations_by_community_role"
    t.index ["invitable_id", "status"], name: "index_platform_invitations_on_invitable_id_and_status"
    t.index ["invitable_id"], name: "platform_invitations_by_invitable"
    t.index ["invitee_email", "invitable_id"], name: "idx_on_invitee_email_invitable_id_5a7d642388", unique: true
    t.index ["invitee_email"], name: "index_pending_invitations_on_invitee_email", where: "((status)::text = 'pending'::text)"
    t.index ["invitee_email"], name: "platform_invitations_by_invitee_email"
    t.index ["invitee_id"], name: "platform_invitations_by_invitee"
    t.index ["inviter_id"], name: "platform_invitations_by_inviter"
    t.index ["locale"], name: "by_better_together_platform_invitations_locale"
    t.index ["platform_role_id"], name: "platform_invitations_by_platform_role"
    t.index ["status"], name: "platform_invitations_by_status"
    t.index ["token"], name: "platform_invitations_by_token", unique: true
    t.index ["valid_from"], name: "platform_invitations_by_valid_from"
    t.index ["valid_until"], name: "platform_invitations_by_valid_until"
  end

  create_table "better_together_platform_snippet_audits", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "snippet_id", null: false
    t.uuid "actor_id"
    t.string "action", null: false
    t.string "snippet_name"
    t.jsonb "change_set", default: {}, null: false
    t.index ["actor_id"], name: "index_better_together_platform_snippet_audits_on_actor_id"
    t.index ["platform_id"], name: "index_better_together_platform_snippet_audits_on_platform_id"
    t.index ["snippet_id"], name: "index_better_together_platform_snippet_audits_on_snippet_id"
  end

  create_table "better_together_platform_snippets", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "name", null: false
    t.string "location", null: false
    t.string "kind", null: false
    t.text "content"
    t.string "src"
    t.boolean "enabled", default: false, null: false
    t.integer "position", null: false
    t.string "consent_category", default: "none", null: false
    t.string "applies_to", default: "all", null: false
    t.text "notes"
    t.uuid "updated_by_id"
    t.index ["platform_id", "location", "position"], name: "index_bt_platform_snippets_on_platform_location_position"
    t.index ["platform_id"], name: "index_better_together_platform_snippets_on_platform_id"
    t.index ["updated_by_id"], name: "index_better_together_platform_snippets_on_updated_by_id"
  end

  create_table "better_together_platform_trusted_domains", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "role_id", null: false
    t.uuid "created_by_id"
    t.string "domain", null: false
    t.boolean "enabled", default: true, null: false
    t.boolean "include_subdomains", default: false, null: false
    t.boolean "public_domain_confirmed", default: false, null: false
    t.boolean "role_ceiling_confirmed", default: false, null: false
    t.text "note"
    t.index ["created_by_id"], name: "idx_bt_trusted_domains_on_created_by_id"
    t.index ["platform_id", "domain"], name: "idx_bt_trusted_domains_unique", unique: true
    t.index ["platform_id"], name: "idx_bt_trusted_domains_on_platform_id"
    t.index ["role_id"], name: "idx_bt_trusted_domains_on_role_id"
  end

  create_table "better_together_platforms", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.boolean "host", default: false, null: false
    t.boolean "protected", default: false, null: false
    t.uuid "community_id", null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.string "url", null: false
    t.string "time_zone", null: false
    t.jsonb "settings", default: {}, null: false
    t.uuid "creator_id"
    t.uuid "storage_configuration_id"
    t.string "type", null: false
    t.string "locality", default: "local", null: false
    t.index ["community_id"], name: "by_platform_community"
    t.index ["creator_id"], name: "by_better_together_platforms_creator"
    t.index ["host"], name: "index_better_together_platforms_on_host", unique: true, where: "(host IS TRUE)"
    t.index ["identifier"], name: "index_better_together_platforms_on_identifier", unique: true
    t.index ["locality"], name: "index_better_together_platforms_on_locality"
    t.index ["privacy"], name: "by_platform_privacy"
    t.index ["storage_configuration_id"], name: "index_better_together_platforms_on_storage_configuration_id"
    t.index ["type"], name: "index_better_together_platforms_on_type"
    t.index ["url"], name: "index_better_together_platforms_on_url", unique: true
  end

  create_table "better_together_posts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "type", default: "BetterTogether::Post", null: false
    t.string "identifier", limit: 100, null: false
    t.boolean "protected", default: false, null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.datetime "published_at"
    t.uuid "creator_id"
    t.uuid "platform_id", null: false
    t.string "source_id"
    t.datetime "source_updated_at"
    t.datetime "last_synced_at"
    t.jsonb "display_settings", default: {}, null: false
    t.uuid "community_id"
    t.string "federation_visibility", limit: 50, default: "platform_default", null: false
    t.index ["community_id"], name: "by_better_together_posts_community"
    t.index ["creator_id"], name: "by_better_together_posts_creator"
    t.index ["federation_visibility"], name: "by_better_together_posts_federation_visibility"
    t.index ["identifier", "platform_id"], name: "idx_bt_posts_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id", "source_id"], name: "index_bt_posts_on_platform_and_source_id", unique: true, where: "(source_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_posts_on_platform_id"
    t.index ["privacy"], name: "by_better_together_posts_privacy"
    t.index ["published_at"], name: "by_post_publication_date"
  end

  create_table "better_together_quota_balances", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "quota_id", null: false
    t.string "period_key", null: false
    t.bigint "consumed", default: 0, null: false
    t.bigint "reserved", default: 0, null: false
    t.datetime "recalculated_at"
    t.uuid "platform_id"
    t.index ["platform_id"], name: "index_better_together_quota_balances_on_platform_id"
    t.index ["quota_id", "period_key"], name: "index_bt_quota_balances_on_quota_and_period", unique: true
    t.index ["quota_id"], name: "index_bt_quota_balances_on_quota"
  end

  create_table "better_together_quota_grants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "owner_type", null: false
    t.uuid "owner_id", null: false
    t.string "quota_type", null: false
    t.bigint "limit", null: false
    t.string "granted_by_type"
    t.uuid "granted_by_id"
    t.text "reason"
    t.datetime "expires_at"
    t.uuid "platform_id"
    t.index ["granted_by_type", "granted_by_id"], name: "index_bt_quota_grants_on_granted_by"
    t.index ["owner_type", "owner_id", "quota_type"], name: "index_bt_quota_grants_on_owner_and_type"
    t.index ["owner_type", "owner_id"], name: "index_bt_quota_grants_on_owner"
    t.index ["platform_id"], name: "index_bt_quota_grants_on_platform"
  end

  create_table "better_together_quota_reservations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "quota_id", null: false
    t.string "quota_type", null: false
    t.bigint "amount", null: false
    t.string "period_key", null: false
    t.string "subject_type"
    t.uuid "subject_id"
    t.string "actor_type"
    t.uuid "actor_id"
    t.string "owner_type", null: false
    t.uuid "owner_id", null: false
    t.string "status", default: "held", null: false
    t.datetime "expires_at", null: false
    t.datetime "settled_at"
    t.datetime "released_at"
    t.string "idempotency_key", null: false
    t.jsonb "context", default: {}, null: false
    t.uuid "platform_id"
    t.index ["actor_type", "actor_id"], name: "index_bt_quota_reservations_on_actor"
    t.index ["idempotency_key"], name: "index_bt_quota_reservations_on_idempotency_key", unique: true
    t.index ["owner_type", "owner_id"], name: "index_bt_quota_reservations_on_owner"
    t.index ["platform_id"], name: "index_better_together_quota_reservations_on_platform_id"
    t.index ["quota_id"], name: "index_bt_quota_reservations_on_quota"
    t.index ["status", "expires_at"], name: "index_bt_quota_reservations_on_status_and_expiry"
    t.index ["subject_type", "subject_id"], name: "index_bt_quota_reservations_on_subject"
  end

  create_table "better_together_quota_usages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "quota_id", null: false
    t.string "quota_type", null: false
    t.bigint "amount", null: false
    t.string "period_key", null: false
    t.string "subject_type"
    t.uuid "subject_id"
    t.string "actor_type"
    t.uuid "actor_id"
    t.string "owner_type", null: false
    t.uuid "owner_id", null: false
    t.uuid "platform_id"
    t.jsonb "context", default: {}, null: false
    t.string "idempotency_key", null: false
    t.string "event", null: false
    t.index ["actor_type", "actor_id"], name: "index_bt_quota_usages_on_actor"
    t.index ["idempotency_key"], name: "index_bt_quota_usages_on_idempotency_key", unique: true
    t.index ["owner_type", "owner_id"], name: "index_bt_quota_usages_on_owner"
    t.index ["period_key"], name: "index_better_together_quota_usages_on_period_key"
    t.index ["platform_id"], name: "index_better_together_quota_usages_on_platform_id"
    t.index ["quota_id"], name: "index_bt_quota_usages_on_quota"
    t.index ["subject_type", "subject_id", "event"], name: "index_bt_quota_usages_on_subject_and_event", unique: true
    t.index ["subject_type", "subject_id"], name: "index_bt_quota_usages_on_subject"
  end

  create_table "better_together_quotas", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "owner_type", null: false
    t.uuid "owner_id", null: false
    t.string "quota_type", null: false
    t.bigint "limit", null: false
    t.bigint "soft_limit"
    t.string "period", default: "cumulative", null: false
    t.string "status", default: "active", null: false
    t.string "enforcement_mode", default: "shadow", null: false
    t.jsonb "metadata", default: {}, null: false
    t.uuid "platform_id"
    t.index ["owner_type", "owner_id", "quota_type"], name: "index_bt_quota_on_owner_and_type", unique: true
    t.index ["owner_type", "owner_id"], name: "index_bt_quota_on_owner"
    t.index ["platform_id"], name: "index_bt_quota_on_platform"
  end

  create_table "better_together_recurrences", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "schedulable_type", null: false
    t.uuid "schedulable_id", null: false
    t.text "rule", null: false
    t.date "exception_dates", default: [], array: true
    t.date "ends_on"
    t.string "frequency"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ends_on"], name: "index_better_together_recurrences_on_ends_on"
    t.index ["frequency"], name: "index_better_together_recurrences_on_frequency"
    t.index ["schedulable_type", "schedulable_id"], name: "index_better_together_recurrences_on_schedulable"
    t.index ["schedulable_type", "schedulable_id"], name: "index_recurrences_on_schedulable"
  end

  create_table "better_together_redirects", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "from_path", null: false
    t.text "to_path"
    t.integer "status", default: 301, null: false
    t.boolean "active", default: true, null: false
    t.boolean "preserve_query", default: true, null: false
    t.string "source", default: "manual", null: false
    t.text "note"
    t.integer "hit_count", default: 0, null: false
    t.datetime "last_hit_at"
    t.index "platform_id, lower((from_path)::text)", name: "index_bt_redirects_on_platform_and_lower_from_path", unique: true
    t.index ["platform_id"], name: "index_bt_redirects_on_platform_id"
  end

  create_table "better_together_reports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "reporter_id", null: false
    t.uuid "reportable_id", null: false
    t.string "reportable_type", null: false
    t.text "reason"
    t.string "category", null: false
    t.string "harm_level", null: false
    t.string "requested_outcome", null: false
    t.text "private_details"
    t.boolean "consent_to_contact", default: true, null: false
    t.boolean "consent_to_restorative_process", default: false, null: false
    t.boolean "retaliation_risk", default: false, null: false
    t.uuid "platform_id"
    t.index ["category"], name: "index_better_together_reports_on_category"
    t.index ["harm_level"], name: "index_better_together_reports_on_harm_level"
    t.index ["platform_id"], name: "index_better_together_reports_on_platform_id"
    t.index ["reporter_id", "reportable_type", "reportable_id"], name: "index_better_together_reports_uniqueness", unique: true
    t.index ["reporter_id"], name: "index_better_together_reports_on_reporter_id"
  end

  create_table "better_together_resource_permissions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.boolean "protected", default: false, null: false
    t.integer "position", null: false
    t.string "resource_type", null: false
    t.string "action", null: false
    t.string "target", null: false
    t.uuid "platform_id"
    t.index ["platform_id", "identifier"], name: "idx_bt_resource_permissions_on_platform_identifier", unique: true
    t.index ["platform_id", "resource_type", "position"], name: "idx_bt_resource_permissions_on_platform_resource_type_position", unique: true
    t.index ["platform_id"], name: "index_better_together_resource_permissions_on_platform_id"
  end

  create_table "better_together_robots", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id"
    t.string "name", null: false
    t.string "identifier", null: false
    t.string "robot_type", default: "translation", null: false
    t.string "provider", default: "openai", null: false
    t.string "default_model"
    t.string "default_embedding_model"
    t.text "system_prompt"
    t.json "settings", default: {}, null: false
    t.boolean "active", default: true, null: false
    t.index ["active"], name: "index_better_together_robots_on_active"
    t.index ["identifier"], name: "index_bt_global_robots_on_identifier", unique: true, where: "(platform_id IS NULL)"
    t.index ["platform_id", "identifier"], name: "index_bt_robots_on_platform_and_identifier", unique: true
    t.index ["platform_id"], name: "index_better_together_robots_on_platform_id"
    t.index ["provider"], name: "index_better_together_robots_on_provider"
    t.index ["robot_type"], name: "index_better_together_robots_on_robot_type"
  end

  create_table "better_together_role_resource_permissions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "role_id", null: false
    t.uuid "resource_permission_id", null: false
    t.uuid "platform_id"
    t.index ["platform_id"], name: "index_better_together_role_resource_permissions_on_platform_id"
    t.index ["resource_permission_id"], name: "role_resource_permissions_resource_permission"
    t.index ["role_id", "resource_permission_id"], name: "unique_role_resource_permission_index", unique: true
    t.index ["role_id"], name: "role_resource_permissions_role"
  end

  create_table "better_together_roles", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.boolean "protected", default: false, null: false
    t.integer "position", null: false
    t.string "resource_type", null: false
    t.string "type", default: "BetterTogether::Role", null: false
    t.uuid "platform_id"
    t.index ["platform_id", "identifier"], name: "idx_bt_roles_on_platform_identifier", unique: true
    t.index ["platform_id", "resource_type", "position"], name: "idx_bt_roles_on_platform_resource_type_position", unique: true
    t.index ["platform_id"], name: "index_better_together_roles_on_platform_id"
  end

  create_table "better_together_safety_actions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.uuid "safety_case_id", null: false
    t.uuid "actor_id", null: false
    t.uuid "approved_by_id"
    t.string "action_type", null: false
    t.string "status", default: "active", null: false
    t.text "reason", null: false
    t.text "details"
    t.boolean "love_inclusivity_check", default: false, null: false
    t.boolean "solidarity_check", default: false, null: false
    t.boolean "accountability_check", default: false, null: false
    t.boolean "care_check", default: false, null: false
    t.text "values_review_notes"
    t.boolean "requires_second_review", default: false, null: false
    t.datetime "review_at"
    t.datetime "expires_at"
    t.datetime "resolved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id"
    t.index ["action_type"], name: "index_better_together_safety_actions_on_action_type"
    t.index ["actor_id"], name: "index_better_together_safety_actions_on_actor_id"
    t.index ["approved_by_id"], name: "index_better_together_safety_actions_on_approved_by_id"
    t.index ["platform_id"], name: "index_better_together_safety_actions_on_platform_id"
    t.index ["safety_case_id"], name: "index_better_together_safety_actions_on_safety_case_id"
    t.index ["status"], name: "index_better_together_safety_actions_on_status"
  end

  create_table "better_together_safety_agreements", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.uuid "safety_case_id", null: false
    t.uuid "created_by_id", null: false
    t.string "status", default: "proposed", null: false
    t.text "summary", null: false
    t.text "commitments", null: false
    t.boolean "harmed_party_consented", default: false, null: false
    t.boolean "responsible_party_consented", default: false, null: false
    t.datetime "review_at"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id"
    t.index ["created_by_id"], name: "index_better_together_safety_agreements_on_created_by_id"
    t.index ["platform_id"], name: "index_better_together_safety_agreements_on_platform_id"
    t.index ["safety_case_id"], name: "index_better_together_safety_agreements_on_safety_case_id"
    t.index ["status"], name: "index_better_together_safety_agreements_on_status"
  end

  create_table "better_together_safety_cases", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.uuid "report_id", null: false
    t.uuid "assigned_reviewer_id"
    t.string "status", default: "submitted", null: false
    t.string "lane", null: false
    t.string "closure_type"
    t.string "category", null: false
    t.string "harm_level", null: false
    t.string "requested_outcome", null: false
    t.boolean "retaliation_risk", default: false, null: false
    t.boolean "consent_to_contact", default: true, null: false
    t.boolean "consent_to_restorative_process", default: false, null: false
    t.text "closure_summary"
    t.datetime "review_at"
    t.datetime "resolved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id"
    t.index ["assigned_reviewer_id"], name: "index_better_together_safety_cases_on_assigned_reviewer_id"
    t.index ["created_at"], name: "index_better_together_safety_cases_on_created_at"
    t.index ["lane"], name: "index_better_together_safety_cases_on_lane"
    t.index ["platform_id"], name: "index_better_together_safety_cases_on_platform_id"
    t.index ["report_id"], name: "index_better_together_safety_cases_on_report_id"
    t.index ["status"], name: "index_better_together_safety_cases_on_status"
  end

  create_table "better_together_safety_notes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.uuid "safety_case_id", null: false
    t.uuid "author_id", null: false
    t.string "visibility", default: "internal_only", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id"
    t.index ["author_id"], name: "index_better_together_safety_notes_on_author_id"
    t.index ["platform_id"], name: "index_better_together_safety_notes_on_platform_id"
    t.index ["safety_case_id"], name: "index_better_together_safety_notes_on_safety_case_id"
    t.index ["visibility"], name: "index_better_together_safety_notes_on_visibility"
  end

  create_table "better_together_seed_plantings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.string "status", default: "pending", null: false
    t.text "source"
    t.string "planting_type", default: "seed", null: false
    t.uuid "creator_id"
    t.uuid "seed_id"
    t.text "error_message"
    t.jsonb "result", default: {}
    t.datetime "started_at"
    t.datetime "completed_at"
    t.jsonb "metadata", default: {}, null: false
    t.string "privacy", default: "private", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id"
    t.index ["completed_at"], name: "index_better_together_seed_plantings_on_completed_at"
    t.index ["creator_id"], name: "by_better_together_seed_plantings_creator"
    t.index ["planting_type"], name: "index_better_together_seed_plantings_on_planting_type"
    t.index ["platform_id"], name: "index_better_together_seed_plantings_on_platform_id"
    t.index ["privacy"], name: "by_better_together_seed_plantings_privacy"
    t.index ["seed_id"], name: "index_better_together_seed_plantings_on_seed_id"
    t.index ["started_at"], name: "index_better_together_seed_plantings_on_started_at"
    t.index ["status"], name: "index_better_together_seed_plantings_on_status"
  end

  create_table "better_together_seed_provenances", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "seed_id"
    t.uuid "seed_planting_id"
    t.string "packet_id", null: false
    t.string "packet_version"
    t.string "record_type", null: false
    t.string "record_key", null: false
    t.string "record_class", null: false
    t.uuid "record_id", null: false
    t.string "fingerprint", null: false
    t.jsonb "snapshot", default: {}, null: false
    t.index ["platform_id", "packet_id", "record_type", "record_key"], name: "index_bt_seed_provenances_on_platform_packet_record", unique: true
    t.index ["platform_id"], name: "index_better_together_seed_provenances_on_platform_id"
    t.index ["record_class", "record_id"], name: "index_bt_seed_provenances_on_record"
    t.index ["seed_id"], name: "index_better_together_seed_provenances_on_seed_id"
    t.index ["seed_planting_id"], name: "index_better_together_seed_provenances_on_seed_planting_id"
  end

  create_table "better_together_seeds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.string "type", default: "BetterTogether::Seed", null: false
    t.string "seedable_type"
    t.uuid "seedable_id"
    t.uuid "creator_id"
    t.string "identifier", null: false
    t.string "privacy", default: "private", null: false
    t.string "version", null: false
    t.string "created_by", null: false
    t.datetime "seeded_at", null: false
    t.text "description", null: false
    t.jsonb "origin", default: {}, null: false
    t.jsonb "payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id"
    t.index ["creator_id"], name: "by_better_together_seeds_creator"
    t.index ["origin"], name: "index_better_together_seeds_on_origin", using: :gin
    t.index ["payload"], name: "index_better_together_seeds_on_payload", using: :gin
    t.index ["platform_id"], name: "index_better_together_seeds_on_platform_id"
    t.index ["privacy"], name: "by_better_together_seeds_privacy"
    t.index ["seedable_type", "seedable_id"], name: "index_better_together_seeds_on_seedable"
    t.index ["type", "identifier", "platform_id"], name: "index_better_together_seeds_platform_type_and_identifier", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["type", "identifier"], name: "index_better_together_seeds_global_type_and_identifier", unique: true, where: "(platform_id IS NULL)"
  end

  create_table "better_together_short_links", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "code", null: false
    t.string "target_url", null: false
    t.string "status", default: "active", null: false
    t.datetime "expires_at"
    t.integer "click_count", default: 0, null: false
    t.string "linkable_type"
    t.uuid "linkable_id"
    t.uuid "platform_id", null: false
    t.uuid "creator_id"
    t.index ["creator_id"], name: "index_better_together_short_links_on_creator_id"
    t.index ["linkable_type", "linkable_id"], name: "index_better_together_short_links_on_linkable", unique: true
    t.index ["platform_id", "code"], name: "index_better_together_short_links_on_platform_and_code", unique: true
    t.index ["platform_id"], name: "index_better_together_short_links_on_platform_id"
  end

  create_table "better_together_sitemaps", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "locale", default: "en", null: false
    t.index ["platform_id", "locale"], name: "index_sitemaps_on_platform_and_locale", unique: true
  end

  create_table "better_together_social_media_accounts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "platform_name", null: false
    t.string "handle", null: false
    t.string "url"
    t.string "privacy", limit: 50, default: "private", null: false
    t.uuid "contact_detail_id", null: false
    t.uuid "platform_id"
    t.index ["contact_detail_id", "platform_name"], name: "index_bt_sma_on_contact_detail_and_platform", unique: true
    t.index ["contact_detail_id"], name: "idx_on_contact_detail_id_6380b64b3b"
    t.index ["platform_id"], name: "index_better_together_social_media_accounts_on_platform_id"
    t.index ["privacy"], name: "by_better_together_social_media_accounts_privacy"
  end

  create_table "better_together_storage_configurations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.string "name", null: false
    t.string "service_type", default: "local", null: false
    t.string "endpoint"
    t.string "bucket"
    t.string "region"
    t.string "access_key_id"
    t.string "secret_access_key"
    t.string "health_status"
    t.string "health_message"
    t.datetime "health_checked_at"
    t.index ["platform_id"], name: "index_better_together_storage_configurations_on_platform_id"
    t.index ["service_type"], name: "index_better_together_storage_configurations_on_service_type"
  end

  create_table "better_together_trusted_domain_events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id", null: false
    t.uuid "platform_trusted_domain_id"
    t.uuid "actor_id"
    t.uuid "subject_id"
    t.string "event_type", null: false
    t.string "domain", null: false
    t.string "role_identifier"
    t.string "via"
    t.jsonb "details", default: {}, null: false
    t.index ["actor_id"], name: "idx_bt_td_events_on_actor_id"
    t.index ["platform_id", "event_type", "created_at"], name: "idx_bt_td_events_timeline"
    t.index ["platform_id"], name: "idx_bt_td_events_on_platform_id"
    t.index ["platform_trusted_domain_id"], name: "idx_bt_td_events_on_domain_id"
    t.index ["subject_id"], name: "idx_bt_td_events_on_subject_id"
  end

  create_table "better_together_uploads", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "creator_id"
    t.string "identifier", limit: 100, null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.string "type", default: "BetterTogether::Upload", null: false
    t.uuid "platform_id"
    t.index ["creator_id"], name: "by_better_together_files_creator"
    t.index ["identifier", "platform_id"], name: "idx_bt_uploads_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_uploads_on_platform_id"
    t.index ["privacy"], name: "by_better_together_files_privacy"
  end

  create_table "better_together_users", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "current_sign_in_at"
    t.datetime "last_sign_in_at"
    t.string "current_sign_in_ip"
    t.string "last_sign_in_ip"
    t.string "confirmation_token"
    t.datetime "confirmed_at"
    t.datetime "confirmation_sent_at"
    t.string "unconfirmed_email"
    t.integer "failed_attempts", default: 0, null: false
    t.string "unlock_token"
    t.datetime "locked_at"
    t.string "type"
    t.uuid "platform_id", null: false
    t.index "platform_id, lower((email)::text)", name: "index_bt_users_on_platform_and_lower_email", unique: true
    t.index ["confirmation_token"], name: "index_better_together_users_on_confirmation_token", unique: true
    t.index ["platform_id"], name: "index_better_together_users_on_platform_id"
    t.index ["reset_password_token"], name: "index_better_together_users_on_reset_password_token", unique: true
    t.index ["type"], name: "index_better_together_users_on_type"
    t.index ["unlock_token"], name: "index_better_together_users_on_unlock_token", unique: true
  end

  create_table "better_together_weather_current_conditions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "location_id"
    t.datetime "observed_at"
    t.datetime "fetched_at", null: false
    t.jsonb "payload", default: {}, null: false
    t.index ["location_id"], name: "bt_weather_current_by_location", unique: true
  end

  create_table "better_together_weather_forecasts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "location_id"
    t.string "kind", limit: 20, null: false
    t.datetime "issued_at", null: false
    t.datetime "fetched_at", null: false
    t.jsonb "payload", default: {}, null: false
    t.index ["location_id", "kind", "fetched_at"], name: "bt_weather_forecast_latest_fetch"
    t.index ["location_id", "kind", "issued_at"], name: "bt_weather_forecast_unique_issue", unique: true
    t.index ["location_id"], name: "bt_weather_forecast_by_location"
  end

  create_table "better_together_weather_locations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "settlement_id"
    t.uuid "source_id"
    t.string "external_ref", null: false
    t.string "observation_station_ref"
    t.string "precip_station_ref"
    t.float "latitude"
    t.float "longitude"
    t.string "time_zone", default: "UTC", null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "last_current_fetched_at"
    t.datetime "last_forecast_fetched_at"
    t.datetime "last_observations_backfilled_at"
    t.datetime "last_error_at"
    t.text "last_error"
    t.datetime "last_refreshed_at"
    t.index ["settlement_id", "source_id"], name: "bt_weather_location_unique_settlement_source", unique: true
    t.index ["settlement_id"], name: "bt_weather_location_by_settlement"
    t.index ["source_id"], name: "bt_weather_location_by_source"
  end

  create_table "better_together_weather_observations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "location_id"
    t.string "granularity", limit: 10, null: false
    t.datetime "observed_at", null: false
    t.string "origin", limit: 20, null: false
    t.float "temperature_c"
    t.float "temperature_min_c"
    t.float "temperature_max_c"
    t.float "dew_point_c"
    t.float "humidex"
    t.float "wind_chill"
    t.float "humidity_pct"
    t.float "pressure_kpa"
    t.float "wind_speed_kmh"
    t.float "wind_gust_kmh"
    t.float "wind_direction_deg"
    t.float "visibility_km"
    t.float "precip_mm"
    t.float "snow_cm"
    t.string "condition"
    t.jsonb "source_flags", default: {}, null: false
    t.index ["location_id", "granularity", "observed_at"], name: "bt_weather_observation_unique_reading", unique: true
    t.index ["location_id"], name: "bt_weather_observation_by_location"
  end

  create_table "better_together_weather_sources", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.string "adapter_key", null: false
    t.jsonb "config", default: {}, null: false
    t.boolean "enabled", default: true, null: false
    t.index ["identifier"], name: "index_better_together_weather_sources_on_identifier", unique: true
  end

  create_table "better_together_webhook_deliveries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "webhook_endpoint_id", null: false
    t.string "event", null: false
    t.jsonb "payload", default: {}, null: false
    t.integer "response_code"
    t.text "response_body"
    t.datetime "delivered_at"
    t.integer "attempts", default: 0, null: false
    t.string "status", default: "pending", null: false
    t.uuid "platform_id", null: false
    t.index ["delivered_at"], name: "index_better_together_webhook_deliveries_on_delivered_at"
    t.index ["event"], name: "index_better_together_webhook_deliveries_on_event"
    t.index ["platform_id"], name: "index_better_together_webhook_deliveries_on_platform_id"
    t.index ["status"], name: "index_better_together_webhook_deliveries_on_status"
    t.index ["webhook_endpoint_id"], name: "idx_on_webhook_endpoint_id_e214a3b4eb"
  end

  create_table "better_together_webhook_endpoints", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "url", null: false
    t.string "secret", null: false
    t.string "events", default: [], null: false, array: true
    t.boolean "active", default: true, null: false
    t.string "name", null: false
    t.text "description"
    t.uuid "person_id", null: false
    t.uuid "oauth_application_id"
    t.uuid "community_id"
    t.uuid "platform_id"
    t.index ["active"], name: "index_better_together_webhook_endpoints_on_active"
    t.index ["community_id"], name: "index_better_together_webhook_endpoints_on_community_id"
    t.index ["events"], name: "index_better_together_webhook_endpoints_on_events", using: :gin
    t.index ["oauth_application_id"], name: "idx_on_oauth_application_id_da369a7306"
    t.index ["person_id"], name: "index_better_together_webhook_endpoints_on_person_id"
    t.index ["platform_id"], name: "index_better_together_webhook_endpoints_on_platform_id"
  end

  create_table "better_together_website_links", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "url", null: false
    t.string "label", null: false
    t.string "privacy", limit: 50, default: "private", null: false
    t.uuid "contact_detail_id", null: false
    t.uuid "platform_id"
    t.index ["contact_detail_id"], name: "index_better_together_website_links_on_contact_detail_id"
    t.index ["platform_id"], name: "index_better_together_website_links_on_platform_id"
    t.index ["privacy"], name: "by_better_together_website_links_privacy"
  end

  create_table "better_together_wizard_step_definitions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.boolean "protected", default: false, null: false
    t.uuid "wizard_id", null: false
    t.string "template"
    t.string "form_class"
    t.string "message", default: "Please complete this next step.", null: false
    t.integer "step_number", null: false
    t.uuid "platform_id"
    t.index ["identifier", "platform_id"], name: "idx_bt_wizard_step_defs_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_wizard_step_definitions_on_platform_id"
    t.index ["wizard_id", "step_number"], name: "index_wizard_step_definitions_on_wizard_id_and_step_number", unique: true
    t.index ["wizard_id"], name: "by_step_definition_wizard"
  end

  create_table "better_together_wizard_steps", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "wizard_id", null: false
    t.uuid "wizard_step_definition_id", null: false
    t.uuid "creator_id"
    t.string "identifier", limit: 100, null: false
    t.boolean "completed", default: false
    t.integer "step_number", null: false
    t.uuid "platform_id"
    t.index ["creator_id"], name: "by_step_creator"
    t.index ["identifier"], name: "by_step_identifier"
    t.index ["platform_id", "wizard_id", "identifier", "creator_id"], name: "idx_bt_wizard_steps_unique_open_per_platform", unique: true, where: "((completed IS FALSE) AND (platform_id IS NOT NULL))"
    t.index ["platform_id"], name: "index_better_together_wizard_steps_on_platform_id"
    t.index ["wizard_id", "identifier", "creator_id"], name: "index_unique_wizard_steps", unique: true, where: "((completed IS FALSE) AND (platform_id IS NULL))"
    t.index ["wizard_id", "step_number"], name: "index_wizard_steps_on_wizard_id_and_step_number"
    t.index ["wizard_id"], name: "by_step_wizard"
    t.index ["wizard_step_definition_id"], name: "by_step_wizard_step_definition"
  end

  create_table "better_together_wizards", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "identifier", limit: 100, null: false
    t.boolean "protected", default: false, null: false
    t.integer "max_completions", default: 0, null: false
    t.integer "current_completions", default: 0, null: false
    t.datetime "first_completed_at"
    t.datetime "last_completed_at"
    t.text "success_message", default: "Thank you. You have successfully completed the wizard", null: false
    t.string "success_path", default: "/", null: false
    t.uuid "platform_id"
    t.index ["identifier", "platform_id"], name: "idx_bt_wizards_on_identifier_platform_id", unique: true, where: "(platform_id IS NOT NULL)"
    t.index ["platform_id"], name: "index_better_together_wizards_on_platform_id"
  end

  create_table "friendly_id_slugs", force: :cascade do |t|
    t.string "slug", null: false
    t.uuid "sluggable_id", null: false
    t.string "sluggable_type", null: false
    t.string "scope"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "locale", null: false
    t.uuid "platform_id"
    t.index "COALESCE(platform_id, '00000000-0000-0000-0000-000000000000'::uuid), sluggable_type, slug, locale", name: "idx_friendly_id_slugs_unique_per_platform", unique: true
    t.index ["locale"], name: "index_friendly_id_slugs_on_locale"
    t.index ["platform_id"], name: "index_friendly_id_slugs_on_platform_id"
    t.index ["slug", "sluggable_type", "locale"], name: "index_friendly_id_slugs_on_slug_and_sluggable_type_and_locale"
    t.index ["sluggable_type", "sluggable_id"], name: "by_sluggable"
  end

  create_table "mobility_string_translations", force: :cascade do |t|
    t.string "locale", null: false
    t.string "key", null: false
    t.string "value"
    t.string "translatable_type"
    t.uuid "translatable_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["translatable_id", "translatable_type", "key"], name: "index_mobility_string_translations_on_translatable_attribute"
    t.index ["translatable_id", "translatable_type", "locale", "key"], name: "index_mobility_string_translations_on_keys", unique: true
    t.index ["translatable_type", "key", "value", "locale"], name: "index_mobility_string_translations_on_query_keys"
    t.index ["value"], name: "index_mobility_string_translations_on_value_trgm", opclass: :gin_trgm_ops, using: :gin
  end

  create_table "mobility_text_translations", force: :cascade do |t|
    t.string "locale", null: false
    t.string "key", null: false
    t.text "value"
    t.string "translatable_type"
    t.uuid "translatable_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["translatable_id", "translatable_type", "key"], name: "index_mobility_text_translations_on_translatable_attribute"
    t.index ["translatable_id", "translatable_type", "locale", "key"], name: "index_mobility_text_translations_on_keys", unique: true
  end

  create_table "noticed_events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "type"
    t.string "record_type"
    t.uuid "record_id"
    t.jsonb "params"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "notifications_count"
    t.index ["record_type", "record_id"], name: "index_noticed_events_on_record"
  end

  create_table "noticed_notifications", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "type"
    t.uuid "event_id", null: false
    t.string "recipient_type", null: false
    t.uuid "recipient_id", null: false
    t.datetime "read_at", precision: nil
    t.datetime "seen_at", precision: nil
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "platform_id"
    t.index ["event_id"], name: "index_noticed_notifications_on_event_id"
    t.index ["platform_id"], name: "index_noticed_notifications_on_platform_id"
    t.index ["recipient_type", "recipient_id"], name: "index_noticed_notifications_on_recipient"
  end

  create_table "pay_charges", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "platform_id", null: false
    t.uuid "customer_id", null: false
    t.uuid "subscription_id"
    t.string "processor_id", null: false
    t.integer "amount", null: false
    t.string "currency"
    t.integer "application_fee_amount"
    t.integer "amount_refunded"
    t.text "metadata"
    t.text "data"
    t.text "object"
    t.string "stripe_account"
    t.string "type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id", "processor_id"], name: "index_pay_charges_on_customer_id_and_processor_id", unique: true
    t.index ["id", "platform_id"], name: "pay_charges_id_platform_index", unique: true
    t.index ["platform_id"], name: "index_pay_charges_on_platform_id"
    t.index ["subscription_id"], name: "index_pay_charges_on_subscription_id"
  end

  create_table "pay_customers", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "platform_id", null: false
    t.string "owner_type"
    t.uuid "owner_id"
    t.string "processor", null: false
    t.string "processor_id"
    t.boolean "default"
    t.text "data"
    t.text "object"
    t.string "stripe_account"
    t.datetime "deleted_at"
    t.string "type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["id", "platform_id"], name: "pay_customers_id_platform_index", unique: true
    t.index ["platform_id", "owner_type", "owner_id", "deleted_at"], name: "pay_customer_owner_index", unique: true
    t.index ["platform_id"], name: "index_pay_customers_on_platform_id"
    t.index ["processor", "processor_id"], name: "pay_customers_processor_index", unique: true
  end

  create_table "pay_merchants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "platform_id", null: false
    t.string "owner_type"
    t.uuid "owner_id"
    t.string "processor", null: false
    t.string "processor_id"
    t.boolean "default"
    t.text "data"
    t.string "type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["platform_id", "owner_type", "owner_id", "processor"], name: "pay_merchants_platform_owner_index"
    t.index ["platform_id"], name: "index_pay_merchants_on_platform_id"
  end

  create_table "pay_payment_methods", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "platform_id", null: false
    t.uuid "customer_id", null: false
    t.string "processor_id", null: false
    t.boolean "default"
    t.string "payment_method_type"
    t.text "data"
    t.string "stripe_account"
    t.string "type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id", "processor_id"], name: "index_pay_payment_methods_on_customer_id_and_processor_id", unique: true
    t.index ["platform_id"], name: "index_pay_payment_methods_on_platform_id"
  end

  create_table "pay_subscriptions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "platform_id", null: false
    t.uuid "customer_id", null: false
    t.string "name", null: false
    t.string "processor_id", null: false
    t.string "processor_plan", null: false
    t.integer "quantity", default: 1, null: false
    t.string "status", null: false
    t.datetime "current_period_start"
    t.datetime "current_period_end"
    t.datetime "trial_ends_at"
    t.datetime "ends_at"
    t.boolean "metered"
    t.string "pause_behavior"
    t.datetime "pause_starts_at"
    t.datetime "pause_resumes_at"
    t.decimal "application_fee_percent", precision: 8, scale: 2
    t.text "metadata"
    t.text "data"
    t.text "object"
    t.string "stripe_account"
    t.string "payment_method_id"
    t.string "type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id", "processor_id"], name: "index_pay_subscriptions_on_customer_id_and_processor_id", unique: true
    t.index ["id", "platform_id"], name: "pay_subscriptions_id_platform_index", unique: true
    t.index ["metered"], name: "index_pay_subscriptions_on_metered"
    t.index ["pause_starts_at"], name: "index_pay_subscriptions_on_pause_starts_at"
    t.index ["platform_id"], name: "index_pay_subscriptions_on_platform_id"
  end

  create_table "pay_webhooks", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "processor"
    t.string "event_type"
    t.text "event"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "better_together_activities", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_addresses", "better_together_contact_details", column: "contact_detail_id"
  add_foreign_key "better_together_addresses", "better_together_geography_countries", column: "country_id", on_delete: :nullify
  add_foreign_key "better_together_addresses", "better_together_geography_settlements", column: "settlement_id", on_delete: :nullify
  add_foreign_key "better_together_addresses", "better_together_geography_states", column: "state_id", on_delete: :nullify
  add_foreign_key "better_together_addresses", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_agent_grants", "better_together_communities", column: "community_id", on_delete: :cascade
  add_foreign_key "better_together_agent_grants", "better_together_people", column: "granted_by_id", on_delete: :nullify
  add_foreign_key "better_together_agent_grants", "better_together_people", column: "operator_id", on_delete: :cascade
  add_foreign_key "better_together_agent_grants", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_agent_grants", "better_together_robots", column: "robot_id"
  add_foreign_key "better_together_agreement_participants", "better_together_agreements", column: "agreement_id"
  add_foreign_key "better_together_agreement_participants", "better_together_people", column: "person_id"
  add_foreign_key "better_together_agreement_participants", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_agreement_terms", "better_together_agreements", column: "agreement_id"
  add_foreign_key "better_together_agreement_terms", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_agreements", "better_together_pages", column: "page_id"
  add_foreign_key "better_together_agreements", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_agreements", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_ai_log_translations", "better_together_people", column: "initiator_id"
  add_foreign_key "better_together_ai_log_translations", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_authorships", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_agreement_requirements", "better_together_agreements", column: "agreement_id"
  add_foreign_key "better_together_billing_agreement_requirements", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_credit_accounts", "better_together_people", column: "holder_id", on_delete: :nullify
  add_foreign_key "better_together_billing_credit_accounts", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_credit_entries", "better_together_billing_credit_accounts", column: ["credit_account_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_credit_entries_account_platform"
  add_foreign_key "better_together_billing_credit_entries", "better_together_billing_credit_entries", column: ["reverses_entry_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_credit_entries_reverses_platform"
  add_foreign_key "better_together_billing_credit_entries", "better_together_billing_credit_lots", column: ["credit_lot_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_credit_entries_lot_platform"
  add_foreign_key "better_together_billing_credit_entries", "better_together_people", column: "actor_id", on_delete: :nullify
  add_foreign_key "better_together_billing_credit_entries", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_credit_lots", "better_together_billing_credit_accounts", column: ["credit_account_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_credit_lots_account_platform"
  add_foreign_key "better_together_billing_credit_lots", "better_together_people", column: "granted_by_id", on_delete: :nullify
  add_foreign_key "better_together_billing_credit_lots", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_default_addresses", "better_together_addresses", column: "address_id", on_delete: :cascade
  add_foreign_key "better_together_billing_default_addresses", "better_together_people", column: "person_id", on_delete: :cascade
  add_foreign_key "better_together_billing_default_addresses", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_entitlement_grants", "better_together_billing_entitlements", column: ["entitlement_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_ent_grants_entitlement_platform"
  add_foreign_key "better_together_billing_entitlement_grants", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_entitlements", "better_together_billing_orders", column: ["order_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_entitlements_order_platform"
  add_foreign_key "better_together_billing_entitlements", "better_together_billing_products", column: "product_id"
  add_foreign_key "better_together_billing_entitlements", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_entitlements", "pay_subscriptions", column: ["pay_subscription_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_entitlements_subscription_platform"
  add_foreign_key "better_together_billing_events", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_grants", "better_together_billing_products", column: "product_id"
  add_foreign_key "better_together_billing_grants", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_hosted_accounts", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_line_items", "better_together_billing_orders", column: ["order_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_line_items_order_platform"
  add_foreign_key "better_together_billing_line_items", "better_together_billing_tax_categories", column: ["tax_category_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_line_items_tax_category_platform"
  add_foreign_key "better_together_billing_line_items", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_notification_receipts", "better_together_people", column: "recipient_id", on_delete: :cascade
  add_foreign_key "better_together_billing_notification_receipts", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_offline_payments", "better_together_billing_orders", column: ["order_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_offline_payments_order_platform"
  add_foreign_key "better_together_billing_offline_payments", "better_together_billing_payments", column: ["payment_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_offline_payments_payment_platform"
  add_foreign_key "better_together_billing_offline_payments", "better_together_people", column: "confirmed_by_id", on_delete: :nullify
  add_foreign_key "better_together_billing_offline_payments", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_order_agreement_acceptances", "better_together_agreements", column: "agreement_id"
  add_foreign_key "better_together_billing_order_agreement_acceptances", "better_together_billing_orders", column: ["order_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_order_acc_order_platform"
  add_foreign_key "better_together_billing_order_agreement_acceptances", "better_together_people", column: "signer_id"
  add_foreign_key "better_together_billing_order_agreement_acceptances", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_order_documents", "better_together_billing_orders", column: ["order_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_order_docs_order_platform"
  add_foreign_key "better_together_billing_order_documents", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_order_documents", "better_together_uploads", column: "upload_id"
  add_foreign_key "better_together_billing_orders", "better_together_addresses", column: "billing_address_id", on_delete: :nullify
  add_foreign_key "better_together_billing_orders", "better_together_billing_tax_registrations", column: ["tax_registration_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_orders_tax_registration_platform"
  add_foreign_key "better_together_billing_orders", "better_together_geography_settlements", column: "tax_settlement_id"
  add_foreign_key "better_together_billing_orders", "better_together_people", column: "buyer_id"
  add_foreign_key "better_together_billing_orders", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_orders", "pay_subscriptions", column: ["pay_subscription_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_orders_pay_subscription_platform"
  add_foreign_key "better_together_billing_payments", "better_together_billing_orders", column: ["order_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_payments_order_platform"
  add_foreign_key "better_together_billing_payments", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_payments", "pay_charges", column: ["pay_charge_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_payments_pay_charge_platform"
  add_foreign_key "better_together_billing_prices", "better_together_billing_products", column: "product_id"
  add_foreign_key "better_together_billing_prices", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_processor_settings", "better_together_people", column: "acknowledged_by_id", on_delete: :nullify
  add_foreign_key "better_together_billing_processor_settings", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_products", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_promotion_redemptions", "better_together_billing_credit_lots", column: ["credit_lot_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_promo_redemptions_lot_platform"
  add_foreign_key "better_together_billing_promotion_redemptions", "better_together_billing_promotions", column: ["promotion_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_promo_redemptions_promotion_platform"
  add_foreign_key "better_together_billing_promotion_redemptions", "better_together_people", column: "person_id", on_delete: :nullify
  add_foreign_key "better_together_billing_promotion_redemptions", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_promotions", "better_together_people", column: "created_by_id", on_delete: :nullify
  add_foreign_key "better_together_billing_promotions", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_purchase_requirements", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_refund_requests", "better_together_billing_orders", column: "order_id"
  add_foreign_key "better_together_billing_refund_requests", "better_together_people", column: "decided_by_id", on_delete: :nullify
  add_foreign_key "better_together_billing_refund_requests", "better_together_people", column: "requester_id"
  add_foreign_key "better_together_billing_refund_requests", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_refunds", "better_together_billing_payments", column: ["payment_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_refunds_payment_platform"
  add_foreign_key "better_together_billing_refunds", "better_together_people", column: "recorded_by_id", on_delete: :nullify
  add_foreign_key "better_together_billing_refunds", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_subscription_periods", "better_together_billing_orders", column: ["order_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_sub_periods_order_platform"
  add_foreign_key "better_together_billing_subscription_periods", "better_together_billing_subscription_terms", column: ["subscription_term_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_sub_periods_term_platform"
  add_foreign_key "better_together_billing_subscription_periods", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_subscription_terms", "better_together_billing_orders", column: "pending_plan_order_id", on_delete: :nullify
  add_foreign_key "better_together_billing_subscription_terms", "better_together_billing_prices", column: "pending_price_id", on_delete: :nullify
  add_foreign_key "better_together_billing_subscription_terms", "better_together_billing_prices", column: ["price_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_sub_terms_price_platform"
  add_foreign_key "better_together_billing_subscription_terms", "better_together_billing_products", column: "pending_plan_id", on_delete: :nullify
  add_foreign_key "better_together_billing_subscription_terms", "better_together_billing_products", column: ["plan_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_sub_terms_plan_platform"
  add_foreign_key "better_together_billing_subscription_terms", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_subscription_terms", "pay_subscriptions", column: ["pay_subscription_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_sub_terms_subscription_platform"
  add_foreign_key "better_together_billing_tax_categories", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_tax_lines", "better_together_billing_line_items", column: ["line_item_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_tax_lines_line_item_platform"
  add_foreign_key "better_together_billing_tax_lines", "better_together_billing_orders", column: ["order_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_tax_lines_order_platform"
  add_foreign_key "better_together_billing_tax_lines", "better_together_billing_tax_rates", column: ["tax_rate_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_tax_lines_rate_platform"
  add_foreign_key "better_together_billing_tax_lines", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_tax_rates", "better_together_billing_tax_categories", column: ["tax_category_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_tax_rates_category_platform"
  add_foreign_key "better_together_billing_tax_rates", "better_together_billing_tax_zones", column: ["tax_zone_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_bt_billing_tax_rates_zone_platform"
  add_foreign_key "better_together_billing_tax_rates", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_tax_registrations", "better_together_geography_countries", column: "country_id", on_delete: :nullify
  add_foreign_key "better_together_billing_tax_registrations", "better_together_geography_states", column: "state_id", on_delete: :nullify
  add_foreign_key "better_together_billing_tax_registrations", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_billing_tax_zones", "better_together_geography_countries", column: "country_id"
  add_foreign_key "better_together_billing_tax_zones", "better_together_geography_settlements", column: "settlement_id"
  add_foreign_key "better_together_billing_tax_zones", "better_together_geography_states", column: "state_id"
  add_foreign_key "better_together_billing_tax_zones", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_calendar_entries", "better_together_calendars", column: "calendar_id"
  add_foreign_key "better_together_calendar_entries", "better_together_events", column: "event_id"
  add_foreign_key "better_together_calendar_entries", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_calendars", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_calendars", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_calendars", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_calls_for_interest", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_calls_for_interest", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_categories", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_categorizations", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_checklist_items", "better_together_checklist_items", column: "parent_id"
  add_foreign_key "better_together_checklist_items", "better_together_checklists", column: "checklist_id"
  add_foreign_key "better_together_checklist_items", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_checklist_items", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_checklists", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_checklists", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_comments", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_comments", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_communities", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_communities", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_contact_details", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_content_blocks", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_content_blocks", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_content_page_blocks", "better_together_content_blocks", column: "block_id"
  add_foreign_key "better_together_content_page_blocks", "better_together_pages", column: "page_id"
  add_foreign_key "better_together_content_platform_blocks", "better_together_content_blocks", column: "block_id"
  add_foreign_key "better_together_content_platform_blocks", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_content_security_findings", "better_together_content_security_items", column: "item_id"
  add_foreign_key "better_together_content_security_findings", "better_together_content_security_scan_events", column: "scan_event_id"
  add_foreign_key "better_together_content_security_findings", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_content_security_findings", "better_together_safety_cases", column: "safety_case_id"
  add_foreign_key "better_together_content_security_items", "active_storage_blobs", column: "blob_id"
  add_foreign_key "better_together_content_security_items", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_content_security_items", "better_together_safety_cases", column: "safety_case_id"
  add_foreign_key "better_together_content_security_scan_events", "better_together_content_security_items", column: "item_id"
  add_foreign_key "better_together_content_security_scan_events", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_content_security_subjects", "active_storage_blobs"
  add_foreign_key "better_together_content_security_subjects", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_conversation_participants", "better_together_conversations", column: "conversation_id"
  add_foreign_key "better_together_conversation_participants", "better_together_people", column: "person_id"
  add_foreign_key "better_together_conversation_participants", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_conversations", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_conversations", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_email_addresses", "better_together_contact_details", column: "contact_detail_id"
  add_foreign_key "better_together_email_addresses", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_event_attendances", "better_together_event_occurrences", column: "event_occurrence_id"
  add_foreign_key "better_together_event_attendances", "better_together_events", column: "event_id"
  add_foreign_key "better_together_event_attendances", "better_together_people", column: "person_id"
  add_foreign_key "better_together_event_attendances", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_event_hosts", "better_together_events", column: "event_id"
  add_foreign_key "better_together_event_hosts", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_event_occurrences", "better_together_events", column: "event_id"
  add_foreign_key "better_together_event_series_sessions", "better_together_events", column: "series_id"
  add_foreign_key "better_together_event_series_sessions", "better_together_events", column: "session_id"
  add_foreign_key "better_together_events", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_events", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_feature_access_grants", "better_together_people", column: "granted_by_person_id"
  add_foreign_key "better_together_feature_access_grants", "better_together_people", column: "person_id"
  add_foreign_key "better_together_feature_access_grants", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_federation_access_tokens", "better_together_platform_connections", column: "platform_connection_id"
  add_foreign_key "better_together_federation_content_grants", "better_together_platform_connections", column: "platform_connection_id"
  add_foreign_key "better_together_geography_continents", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_geography_countries", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_geography_country_continents", "better_together_geography_continents", column: "continent_id"
  add_foreign_key "better_together_geography_country_continents", "better_together_geography_countries", column: "country_id"
  add_foreign_key "better_together_geography_geospatial_spaces", "better_together_geography_spaces", column: "space_id"
  add_foreign_key "better_together_geography_locatable_locations", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_geography_maps", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_geography_maps", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_geography_region_settlements", "better_together_geography_regions", column: "region_id"
  add_foreign_key "better_together_geography_region_settlements", "better_together_geography_settlements", column: "settlement_id"
  add_foreign_key "better_together_geography_regions", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_geography_regions", "better_together_geography_countries", column: "country_id"
  add_foreign_key "better_together_geography_regions", "better_together_geography_states", column: "state_id"
  add_foreign_key "better_together_geography_settlement_identifiers", "better_together_geography_settlements", column: "settlement_id"
  add_foreign_key "better_together_geography_settlement_statuses", "better_together_geography_settlements", column: "settlement_id"
  add_foreign_key "better_together_geography_settlements", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_geography_settlements", "better_together_geography_countries", column: "country_id"
  add_foreign_key "better_together_geography_settlements", "better_together_geography_states", column: "state_id"
  add_foreign_key "better_together_geography_spaces", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_geography_states", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_geography_states", "better_together_geography_countries", column: "country_id"
  add_foreign_key "better_together_identifications", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_inbound_email_messages", "action_mailbox_inbound_emails", column: "inbound_email_id", on_delete: :nullify
  add_foreign_key "better_together_inbound_email_messages", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_inbound_email_reply_tokens", "better_together_people", column: "recipient_id"
  add_foreign_key "better_together_inbound_email_reply_tokens", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_infrastructure_building_connections", "better_together_infrastructure_buildings", column: "building_id"
  add_foreign_key "better_together_infrastructure_buildings", "better_together_addresses", column: "address_id"
  add_foreign_key "better_together_infrastructure_buildings", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_infrastructure_buildings", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_infrastructure_buildings", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_infrastructure_floors", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_infrastructure_floors", "better_together_infrastructure_buildings", column: "building_id"
  add_foreign_key "better_together_infrastructure_floors", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_infrastructure_floors", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_infrastructure_rooms", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_infrastructure_rooms", "better_together_infrastructure_floors", column: "floor_id"
  add_foreign_key "better_together_infrastructure_rooms", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_infrastructure_rooms", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_invitations", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_invitations", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_invitations", "better_together_roles", column: "role_id"
  add_foreign_key "better_together_joatu_agreements", "better_together_joatu_offers", column: "offer_id"
  add_foreign_key "better_together_joatu_agreements", "better_together_joatu_requests", column: "request_id"
  add_foreign_key "better_together_joatu_agreements", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_joatu_offers", "better_together_addresses", column: "address_id"
  add_foreign_key "better_together_joatu_offers", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_joatu_offers", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_joatu_requests", "better_together_addresses", column: "address_id"
  add_foreign_key "better_together_joatu_requests", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_joatu_requests", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_joatu_response_links", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_joatu_response_links", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_jwt_denylists", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_membership_events", "better_together_people", column: "actor_id"
  add_foreign_key "better_together_membership_events", "better_together_people", column: "member_id"
  add_foreign_key "better_together_membership_events", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_message_requests", "better_together_people", column: "recipient_id", on_delete: :cascade
  add_foreign_key "better_together_message_requests", "better_together_people", column: "sender_id", on_delete: :cascade
  add_foreign_key "better_together_message_requests", "better_together_platforms", column: "platform_id", on_delete: :cascade
  add_foreign_key "better_together_messages", "better_together_conversations", column: "conversation_id"
  add_foreign_key "better_together_messages", "better_together_people", column: "sender_id"
  add_foreign_key "better_together_messages", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_metrics_billing_reports", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_metrics_billing_reports", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_metrics_downloads", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_metrics_link_checker_reports", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_metrics_link_checker_reports", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_metrics_link_click_reports", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_metrics_link_click_reports", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_metrics_link_clicks", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_metrics_page_view_reports", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_metrics_page_view_reports", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_metrics_page_views", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_metrics_rich_text_links", "action_text_rich_texts", column: "rich_text_id"
  add_foreign_key "better_together_metrics_rich_text_links", "better_together_content_links", column: "link_id"
  add_foreign_key "better_together_metrics_rich_text_links", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_metrics_search_queries", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_metrics_shares", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_metrics_short_link_visits", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_metrics_short_link_visits", "better_together_short_links", column: "short_link_id"
  add_foreign_key "better_together_metrics_user_account_reports", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_metrics_user_account_reports", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_navigation_areas", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_navigation_items", "better_together_navigation_areas", column: "navigation_area_id"
  add_foreign_key "better_together_navigation_items", "better_together_navigation_items", column: "parent_id"
  add_foreign_key "better_together_navigation_items", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_oauth_access_grants", "better_together_oauth_applications", column: "application_id"
  add_foreign_key "better_together_oauth_access_grants", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_oauth_access_grants", "better_together_users", column: "resource_owner_id"
  add_foreign_key "better_together_oauth_access_tokens", "better_together_oauth_applications", column: "application_id"
  add_foreign_key "better_together_oauth_access_tokens", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_oauth_access_tokens", "better_together_users", column: "resource_owner_id"
  add_foreign_key "better_together_oauth_applications", "better_together_communities", column: "community_id", on_delete: :cascade
  add_foreign_key "better_together_oauth_applications", "better_together_people", column: "owner_id"
  add_foreign_key "better_together_oauth_applications", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_oauth_applications", "better_together_robots", column: "robot_id", on_delete: :cascade
  add_foreign_key "better_together_pages", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_pages", "better_together_navigation_areas", column: "sidebar_nav_id"
  add_foreign_key "better_together_pages", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_pages", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_people", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_people", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_person_access_grants", "better_together_people", column: "grantee_person_id"
  add_foreign_key "better_together_person_access_grants", "better_together_people", column: "grantor_person_id"
  add_foreign_key "better_together_person_access_grants", "better_together_person_links", column: "person_link_id"
  add_foreign_key "better_together_person_blocks", "better_together_people", column: "blocked_id"
  add_foreign_key "better_together_person_blocks", "better_together_people", column: "blocker_id"
  add_foreign_key "better_together_person_blocks", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_person_checklist_items", "better_together_checklist_items", column: "checklist_item_id"
  add_foreign_key "better_together_person_checklist_items", "better_together_checklists", column: "checklist_id"
  add_foreign_key "better_together_person_checklist_items", "better_together_people", column: "person_id"
  add_foreign_key "better_together_person_checklist_items", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_person_community_memberships", "better_together_communities", column: "joinable_id"
  add_foreign_key "better_together_person_community_memberships", "better_together_people", column: "member_id"
  add_foreign_key "better_together_person_community_memberships", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_person_community_memberships", "better_together_roles", column: "role_id"
  add_foreign_key "better_together_person_data_exports", "better_together_people", column: "person_id"
  add_foreign_key "better_together_person_data_exports", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_person_deletion_requests", "better_together_people", column: "person_id"
  add_foreign_key "better_together_person_deletion_requests", "better_together_people", column: "reviewed_by_id"
  add_foreign_key "better_together_person_deletion_requests", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_person_linked_seeds", "better_together_people", column: "recipient_person_id"
  add_foreign_key "better_together_person_linked_seeds", "better_together_person_access_grants", column: "person_access_grant_id"
  add_foreign_key "better_together_person_linked_seeds", "better_together_platforms", column: "source_platform_id"
  add_foreign_key "better_together_person_links", "better_together_people", column: "source_person_id"
  add_foreign_key "better_together_person_links", "better_together_people", column: "target_person_id"
  add_foreign_key "better_together_person_links", "better_together_platform_connections", column: "platform_connection_id"
  add_foreign_key "better_together_person_messaging_grants", "better_together_people", column: "grantee_id", on_delete: :cascade
  add_foreign_key "better_together_person_messaging_grants", "better_together_people", column: "grantor_id", on_delete: :cascade
  add_foreign_key "better_together_person_messaging_grants", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_person_platform_integrations", "better_together_people", column: "person_id"
  add_foreign_key "better_together_person_platform_integrations", "better_together_platforms", column: "local_platform_id"
  add_foreign_key "better_together_person_platform_integrations", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_person_platform_integrations", "better_together_users", column: "user_id"
  add_foreign_key "better_together_person_platform_memberships", "better_together_people", column: "member_id"
  add_foreign_key "better_together_person_platform_memberships", "better_together_platforms", column: "joinable_id"
  add_foreign_key "better_together_person_platform_memberships", "better_together_roles", column: "role_id"
  add_foreign_key "better_together_person_purge_audits", "better_together_people", column: "person_id"
  add_foreign_key "better_together_person_purge_audits", "better_together_people", column: "reviewed_by_id"
  add_foreign_key "better_together_person_purge_audits", "better_together_person_deletion_requests", column: "person_deletion_request_id"
  add_foreign_key "better_together_person_purge_audits", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_phone_numbers", "better_together_contact_details", column: "contact_detail_id"
  add_foreign_key "better_together_phone_numbers", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_places", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_places", "better_together_geography_spaces", column: "space_id"
  add_foreign_key "better_together_places", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_places", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_platform_associations", "better_together_people", column: "accepted_by_id"
  add_foreign_key "better_together_platform_associations", "better_together_people", column: "requested_by_id"
  add_foreign_key "better_together_platform_associations", "better_together_people", column: "status_changed_by_id"
  add_foreign_key "better_together_platform_associations", "better_together_platform_associations", column: "delegated_from_id"
  add_foreign_key "better_together_platform_associations", "better_together_platforms", column: "managed_platform_id"
  add_foreign_key "better_together_platform_associations", "better_together_platforms", column: "operator_platform_id"
  add_foreign_key "better_together_platform_connections", "better_together_platforms", column: "source_platform_id"
  add_foreign_key "better_together_platform_connections", "better_together_platforms", column: "target_platform_id"
  add_foreign_key "better_together_platform_deletion_requests", "better_together_people", column: "requested_by_id"
  add_foreign_key "better_together_platform_deletion_requests", "better_together_people", column: "reviewed_by_id"
  add_foreign_key "better_together_platform_deletion_requests", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_platform_domains", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_platform_identity_provider_domains", "better_together_platform_domains", column: "platform_domain_id"
  add_foreign_key "better_together_platform_identity_provider_domains", "better_together_platform_identity_providers", column: "platform_identity_provider_id"
  add_foreign_key "better_together_platform_identity_providers", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_platform_identity_providers", "better_together_platforms", column: "provider_platform_id"
  add_foreign_key "better_together_platform_invitations", "better_together_people", column: "invitee_id"
  add_foreign_key "better_together_platform_invitations", "better_together_people", column: "inviter_id"
  add_foreign_key "better_together_platform_invitations", "better_together_platforms", column: "invitable_id"
  add_foreign_key "better_together_platform_invitations", "better_together_roles", column: "community_role_id"
  add_foreign_key "better_together_platform_invitations", "better_together_roles", column: "platform_role_id"
  add_foreign_key "better_together_platform_snippet_audits", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_platform_snippets", "better_together_people", column: "updated_by_id"
  add_foreign_key "better_together_platform_snippets", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_platform_trusted_domains", "better_together_people", column: "created_by_id"
  add_foreign_key "better_together_platform_trusted_domains", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_platform_trusted_domains", "better_together_roles", column: "role_id"
  add_foreign_key "better_together_platforms", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_platforms", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_platforms", "better_together_storage_configurations", column: "storage_configuration_id", deferrable: :deferred
  add_foreign_key "better_together_posts", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_posts", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_posts", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_quota_balances", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_quota_balances", "better_together_quotas", column: "quota_id"
  add_foreign_key "better_together_quota_grants", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_quota_reservations", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_quota_reservations", "better_together_quotas", column: "quota_id"
  add_foreign_key "better_together_quota_usages", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_quota_usages", "better_together_quotas", column: "quota_id"
  add_foreign_key "better_together_quotas", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_redirects", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_reports", "better_together_people", column: "reporter_id"
  add_foreign_key "better_together_reports", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_resource_permissions", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_robots", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_role_resource_permissions", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_role_resource_permissions", "better_together_resource_permissions", column: "resource_permission_id"
  add_foreign_key "better_together_role_resource_permissions", "better_together_roles", column: "role_id"
  add_foreign_key "better_together_roles", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_safety_actions", "better_together_people", column: "actor_id"
  add_foreign_key "better_together_safety_actions", "better_together_people", column: "approved_by_id"
  add_foreign_key "better_together_safety_actions", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_safety_actions", "better_together_safety_cases", column: "safety_case_id"
  add_foreign_key "better_together_safety_agreements", "better_together_people", column: "created_by_id"
  add_foreign_key "better_together_safety_agreements", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_safety_agreements", "better_together_safety_cases", column: "safety_case_id"
  add_foreign_key "better_together_safety_cases", "better_together_people", column: "assigned_reviewer_id"
  add_foreign_key "better_together_safety_cases", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_safety_cases", "better_together_reports", column: "report_id"
  add_foreign_key "better_together_safety_notes", "better_together_people", column: "author_id"
  add_foreign_key "better_together_safety_notes", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_safety_notes", "better_together_safety_cases", column: "safety_case_id"
  add_foreign_key "better_together_seed_plantings", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_seed_provenances", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_seed_provenances", "better_together_seed_plantings", column: "seed_planting_id"
  add_foreign_key "better_together_seed_provenances", "better_together_seeds", column: "seed_id"
  add_foreign_key "better_together_seeds", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_short_links", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_sitemaps", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_social_media_accounts", "better_together_contact_details", column: "contact_detail_id"
  add_foreign_key "better_together_social_media_accounts", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_storage_configurations", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_trusted_domain_events", "better_together_people", column: "actor_id", on_delete: :nullify
  add_foreign_key "better_together_trusted_domain_events", "better_together_people", column: "subject_id", on_delete: :nullify
  add_foreign_key "better_together_trusted_domain_events", "better_together_platform_trusted_domains", column: "platform_trusted_domain_id", on_delete: :nullify
  add_foreign_key "better_together_trusted_domain_events", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_uploads", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_uploads", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_users", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_weather_current_conditions", "better_together_weather_locations", column: "location_id"
  add_foreign_key "better_together_weather_forecasts", "better_together_weather_locations", column: "location_id"
  add_foreign_key "better_together_weather_locations", "better_together_geography_settlements", column: "settlement_id"
  add_foreign_key "better_together_weather_locations", "better_together_weather_sources", column: "source_id"
  add_foreign_key "better_together_weather_observations", "better_together_weather_locations", column: "location_id"
  add_foreign_key "better_together_webhook_deliveries", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_webhook_deliveries", "better_together_webhook_endpoints", column: "webhook_endpoint_id"
  add_foreign_key "better_together_webhook_endpoints", "better_together_communities", column: "community_id"
  add_foreign_key "better_together_webhook_endpoints", "better_together_oauth_applications", column: "oauth_application_id"
  add_foreign_key "better_together_webhook_endpoints", "better_together_people", column: "person_id"
  add_foreign_key "better_together_webhook_endpoints", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_website_links", "better_together_contact_details", column: "contact_detail_id"
  add_foreign_key "better_together_website_links", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_wizard_step_definitions", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_wizard_step_definitions", "better_together_wizards", column: "wizard_id"
  add_foreign_key "better_together_wizard_steps", "better_together_people", column: "creator_id"
  add_foreign_key "better_together_wizard_steps", "better_together_platforms", column: "platform_id"
  add_foreign_key "better_together_wizard_steps", "better_together_wizard_step_definitions", column: "wizard_step_definition_id"
  add_foreign_key "better_together_wizard_steps", "better_together_wizards", column: "wizard_id"
  add_foreign_key "better_together_wizards", "better_together_platforms", column: "platform_id"
  add_foreign_key "noticed_notifications", "better_together_platforms", column: "platform_id"
  add_foreign_key "pay_charges", "better_together_platforms", column: "platform_id"
  add_foreign_key "pay_charges", "pay_customers", column: ["customer_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_pay_charges_customer_id_platform"
  add_foreign_key "pay_charges", "pay_subscriptions", column: ["subscription_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_pay_charges_subscription_id_platform"
  add_foreign_key "pay_customers", "better_together_platforms", column: "platform_id"
  add_foreign_key "pay_merchants", "better_together_platforms", column: "platform_id"
  add_foreign_key "pay_payment_methods", "better_together_platforms", column: "platform_id"
  add_foreign_key "pay_payment_methods", "pay_customers", column: ["customer_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_pay_payment_methods_customer_id_platform"
  add_foreign_key "pay_subscriptions", "better_together_platforms", column: "platform_id"
  add_foreign_key "pay_subscriptions", "pay_customers", column: ["customer_id", "platform_id"], primary_key: ["id", "platform_id"], name: "fk_pay_subscriptions_customer_id_platform"
end
