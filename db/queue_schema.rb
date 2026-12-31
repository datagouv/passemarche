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

ActiveRecord::Schema[8.1].define(version: 2026_12_31_140000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "admins", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.integer "role", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_admins_on_email", unique: true
    t.index ["role"], name: "index_admins_on_role"
  end

  create_table "categories", force: :cascade do |t|
    t.string "buyer_label"
    t.string "candidate_label"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "key", null: false
    t.integer "position", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_categories_on_deleted_at"
    t.index ["key"], name: "index_categories_on_key", unique: true
    t.index ["position"], name: "index_categories_on_position"
  end

  create_table "editors", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.boolean "authorized", default: false, null: false
    t.string "buyer_return_url"
    t.boolean "can_create_defense_markets", default: false, null: false
    t.string "candidate_return_url"
    t.string "client_id", null: false
    t.string "client_secret", null: false
    t.string "completion_webhook_url"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.string "webhook_secret"
    t.index ["client_id"], name: "index_editors_on_client_id", unique: true
    t.index ["name"], name: "index_editors_on_name", unique: true
    t.index ["webhook_secret"], name: "index_editors_on_webhook_secret", unique: true, where: "(webhook_secret IS NOT NULL)"
  end

  create_table "grouping_members", force: :cascade do |t|
    t.string "company_name"
    t.datetime "created_at", null: false
    t.string "email"
    t.bigint "grouping_id", null: false
    t.string "invitation_token"
    t.datetime "invitation_token_created_at"
    t.string "lost_type_codes", default: [], null: false, array: true
    t.datetime "lots_changed_at"
    t.datetime "lots_removed_at"
    t.datetime "lots_reviewed_at"
    t.datetime "mandataire_edited_at"
    t.bigint "market_application_id"
    t.bigint "public_market_id", null: false
    t.integer "role", null: false
    t.string "siret", null: false
    t.integer "status", default: 0, null: false
    t.string "status_before_to_complete"
    t.datetime "to_complete_at"
    t.string "to_complete_reason"
    t.datetime "transmitted_at"
    t.string "type_codes_before_to_complete", default: [], null: false, array: true
    t.datetime "updated_at", null: false
    t.bigint "withdrawn_lot_ids", default: [], null: false, array: true
    t.index ["grouping_id", "siret"], name: "index_grouping_members_on_grouping_id_and_siret", unique: true
    t.index ["grouping_id"], name: "index_grouping_members_on_grouping_id"
    t.index ["grouping_id"], name: "index_grouping_members_on_grouping_id_single_mandataire", unique: true, where: "(role = 0)"
    t.index ["invitation_token"], name: "index_grouping_members_on_invitation_token", unique: true
    t.index ["market_application_id"], name: "index_grouping_members_on_market_application_id"
    t.index ["public_market_id", "siret"], name: "index_grouping_members_on_market_and_mandataire_siret", unique: true, where: "(role = 0)"
    t.index ["public_market_id"], name: "index_grouping_members_on_public_market_id"
  end

  create_table "groupings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "last_submitted_at"
    t.integer "legal_type"
    t.boolean "mixte", default: false, null: false
    t.bigint "public_market_id", null: false
    t.integer "submission_mode"
    t.datetime "submitted_at"
    t.integer "sync_status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["public_market_id"], name: "index_groupings_on_public_market_id"
  end

  create_table "lots", force: :cascade do |t|
    t.string "cpv_code"
    t.datetime "created_at", null: false
    t.bigint "market_type_id"
    t.string "name", null: false
    t.bigint "platform_market_type_id"
    t.integer "position", default: 0, null: false
    t.bigint "public_market_id", null: false
    t.datetime "updated_at", null: false
    t.index ["market_type_id"], name: "index_lots_on_market_type_id"
    t.index ["platform_market_type_id"], name: "index_lots_on_platform_market_type_id"
    t.index ["position"], name: "index_lots_on_position"
    t.index ["public_market_id"], name: "index_lots_on_public_market_id"
  end

  create_table "market_application_lots", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "lot_id", null: false
    t.bigint "market_application_id", null: false
    t.datetime "updated_at", null: false
    t.index ["lot_id"], name: "index_market_application_lots_on_lot_id"
    t.index ["market_application_id", "lot_id"], name: "index_market_application_lots_unique", unique: true
    t.index ["market_application_id"], name: "index_market_application_lots_on_market_application_id"
  end

  create_table "market_applications", force: :cascade do |t|
    t.jsonb "api_fetch_status", default: {}, null: false
    t.integer "application_mode"
    t.boolean "attests_no_exclusion_motifs", default: false, null: false
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.string "edit_lock_token"
    t.bigint "edit_locked_by_user_id"
    t.datetime "edit_locked_until"
    t.string "identifier", null: false
    t.datetime "lots_changed_by_platform_at"
    t.boolean "lots_locked", default: false, null: false
    t.string "provider_user_id"
    t.bigint "public_market_id", null: false
    t.string "siret", limit: 14
    t.integer "sync_status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.datetime "started_at"
    t.index ["edit_locked_by_user_id"], name: "index_market_applications_on_edit_locked_by_user_id"
    t.index ["identifier"], name: "index_market_applications_on_identifier", unique: true
    t.index ["provider_user_id"], name: "index_market_applications_on_provider_user_id"
    t.index ["public_market_id"], name: "index_market_applications_on_public_market_id"
    t.index ["siret"], name: "index_market_applications_on_siret"
    t.index ["sync_status"], name: "index_market_applications_on_sync_status"
    t.index ["user_id"], name: "index_market_applications_on_user_id"
  end

  create_table "market_attribute_responses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.boolean "hidden", default: false
    t.bigint "market_application_id", null: false
    t.bigint "market_attribute_id", null: false
    t.integer "source", default: 0, null: false
    t.string "type", null: false
    t.datetime "updated_at", null: false
    t.jsonb "value", default: {}
    t.index ["market_application_id", "market_attribute_id"], name: "idx_on_market_application_id_market_attribute_id_5a6e8c85b1", unique: true
    t.index ["market_application_id"], name: "index_market_attribute_responses_on_market_application_id"
    t.index ["market_attribute_id"], name: "index_market_attribute_responses_on_market_attribute_id"
  end

  create_table "market_attribute_selections", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "market_attribute_id", null: false
    t.bigint "public_market_id", null: false
    t.datetime "updated_at", null: false
    t.index ["market_attribute_id"], name: "index_market_attribute_selections_on_market_attribute_id"
    t.index ["public_market_id", "market_attribute_id"], name: "index_market_attribute_selections_on_market_and_attribute", unique: true
    t.index ["public_market_id"], name: "index_market_attribute_selections_on_public_market_id"
  end

  create_table "market_attributes", force: :cascade do |t|
    t.string "api_key"
    t.string "api_name"
    t.text "buyer_description"
    t.string "buyer_name"
    t.text "candidate_description"
    t.string "candidate_name"
    t.string "category_key", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.integer "input_type", default: 0, null: false
    t.string "key", null: false
    t.boolean "mandatory", default: false, null: false
    t.integer "position", default: 0, null: false
    t.bigint "subcategory_id"
    t.string "subcategory_key", null: false
    t.datetime "updated_at", null: false
    t.index ["api_name", "api_key"], name: "index_market_attributes_on_api_name_and_api_key"
    t.index ["api_name"], name: "index_market_attributes_on_api_name"
    t.index ["deleted_at"], name: "index_market_attributes_on_deleted_at"
    t.index ["input_type"], name: "index_market_attributes_on_input_type"
    t.index ["key"], name: "index_market_attributes_on_key", unique: true
    t.index ["mandatory"], name: "index_market_attributes_on_mandatory"
    t.index ["position"], name: "index_market_attributes_on_position"
    t.index ["subcategory_id"], name: "index_market_attributes_on_subcategory_id"
  end

  create_table "market_attributes_types", id: false, force: :cascade do |t|
    t.bigint "market_attribute_id", null: false
    t.bigint "market_type_id", null: false
    t.index ["market_attribute_id", "market_type_id"], name: "index_market_attributes_types_lookup"
    t.index ["market_type_id", "market_attribute_id"], name: "index_market_types_attributes_unique", unique: true
  end

  create_table "market_types", force: :cascade do |t|
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_market_types_on_code", unique: true
    t.index ["deleted_at"], name: "index_market_types_on_deleted_at"
  end

  create_table "oauth_access_grants", force: :cascade do |t|
    t.bigint "application_id", null: false
    t.datetime "created_at", null: false
    t.integer "expires_in", null: false
    t.text "redirect_uri", null: false
    t.bigint "resource_owner_id", null: false
    t.datetime "revoked_at"
    t.string "scopes", default: "", null: false
    t.string "token", null: false
    t.index ["application_id"], name: "index_oauth_access_grants_on_application_id"
    t.index ["resource_owner_id"], name: "index_oauth_access_grants_on_resource_owner_id"
    t.index ["token"], name: "index_oauth_access_grants_on_token", unique: true
  end

  create_table "oauth_access_tokens", force: :cascade do |t|
    t.bigint "application_id", null: false
    t.datetime "created_at", null: false
    t.integer "expires_in"
    t.string "previous_refresh_token", default: "", null: false
    t.string "refresh_token"
    t.bigint "resource_owner_id"
    t.datetime "revoked_at"
    t.string "scopes"
    t.string "token", null: false
    t.index ["application_id"], name: "index_oauth_access_tokens_on_application_id"
    t.index ["refresh_token"], name: "index_oauth_access_tokens_on_refresh_token", unique: true
    t.index ["resource_owner_id"], name: "index_oauth_access_tokens_on_resource_owner_id"
    t.index ["token"], name: "index_oauth_access_tokens_on_token", unique: true
  end

  create_table "oauth_applications", force: :cascade do |t|
    t.boolean "confidential", default: true, null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.text "redirect_uri", null: false
    t.string "scopes", default: "", null: false
    t.string "secret", null: false
    t.string "uid", null: false
    t.datetime "updated_at", null: false
    t.index ["uid"], name: "index_oauth_applications_on_uid", unique: true
  end

  create_table "public_markets", force: :cascade do |t|
    t.string "buyer_name"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "deadline"
    t.bigint "editor_id", null: false
    t.string "identifier", null: false
    t.integer "lot_limit"
    t.boolean "lot_types_locked", default: false, null: false
    t.text "market_type_codes", default: [], array: true
    t.string "name"
    t.string "provider_user_id"
    t.datetime "published_at"
    t.string "siret", null: false
    t.integer "sync_status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["editor_id"], name: "index_public_markets_on_editor_id"
    t.index ["identifier"], name: "index_public_markets_on_identifier", unique: true
    t.index ["provider_user_id"], name: "index_public_markets_on_provider_user_id"
    t.index ["siret"], name: "index_public_markets_on_siret"
    t.index ["sync_status"], name: "index_public_markets_on_sync_status"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.integer "byte_size", null: false
    t.datetime "created_at", null: false
    t.binary "key", null: false
    t.bigint "key_hash", null: false
    t.binary "value", null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.string "concurrency_key", null: false
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "error"
    t.bigint "job_id", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "active_job_id"
    t.text "arguments"
    t.string "class_name", null: false
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "finished_at"
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at"
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "queue_name", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "hostname"
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.text "metadata"
    t.string "name", null: false
    t.integer "pid", null: false
    t.bigint "supervisor_id"
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.datetime "run_at", null: false
    t.string "task_key", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.text "arguments"
    t.string "class_name"
    t.string "command", limit: 2048
    t.datetime "created_at", null: false
    t.text "description"
    t.string "key", null: false
    t.integer "priority", default: 0
    t.string "queue_name"
    t.string "schedule", null: false
    t.boolean "static", default: true, null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.integer "value", default: 1, null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "subcategories", force: :cascade do |t|
    t.string "buyer_label"
    t.string "candidate_label"
    t.bigint "category_id", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "key", null: false
    t.integer "position", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["category_id", "key"], name: "index_subcategories_on_category_id_and_key", unique: true
    t.index ["category_id"], name: "index_subcategories_on_category_id"
    t.index ["deleted_at"], name: "index_subcategories_on_deleted_at"
    t.index ["position"], name: "index_subcategories_on_position"
  end

  create_table "users", force: :cascade do |t|
    t.datetime "authentication_token_sent_at"
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  create_table "versions", force: :cascade do |t|
    t.datetime "created_at"
    t.string "event", null: false
    t.string "invitation_token_digest"
    t.bigint "item_id", null: false
    t.string "item_type", null: false
    t.bigint "market_application_id"
    t.text "object"
    t.text "object_changes"
    t.string "whodunnit"
    t.index ["created_at"], name: "index_versions_on_created_at"
    t.index ["invitation_token_digest"], name: "index_versions_on_invitation_token_digest"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
    t.index ["market_application_id"], name: "index_versions_on_market_application_id"
    t.index ["whodunnit"], name: "index_versions_on_whodunnit"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "grouping_members", "groupings"
  add_foreign_key "grouping_members", "market_applications"
  add_foreign_key "grouping_members", "public_markets"
  add_foreign_key "groupings", "public_markets"
  add_foreign_key "lots", "market_types"
  add_foreign_key "lots", "market_types", column: "platform_market_type_id"
  add_foreign_key "lots", "public_markets"
  add_foreign_key "market_application_lots", "lots"
  add_foreign_key "market_application_lots", "market_applications"
  add_foreign_key "market_applications", "public_markets"
  add_foreign_key "market_applications", "users"
  add_foreign_key "market_applications", "users", column: "edit_locked_by_user_id"
  add_foreign_key "market_attribute_responses", "market_applications"
  add_foreign_key "market_attribute_responses", "market_attributes"
  add_foreign_key "market_attribute_selections", "market_attributes"
  add_foreign_key "market_attribute_selections", "public_markets"
  add_foreign_key "market_attributes", "subcategories"
  add_foreign_key "oauth_access_grants", "oauth_applications", column: "application_id"
  add_foreign_key "oauth_access_tokens", "oauth_applications", column: "application_id"
  add_foreign_key "public_markets", "editors"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "subcategories", "categories"
end
