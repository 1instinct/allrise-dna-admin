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

ActiveRecord::Schema.define(version: 2026_12_14_000000) do

  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "action_mailbox_inbound_emails", force: :cascade do |t|
    t.integer "status", default: 0, null: false
    t.string "message_id", null: false
    t.string "message_checksum", null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["message_id", "message_checksum"], name: "index_action_mailbox_inbound_emails_uniqueness", unique: true
  end

  create_table "action_text_rich_texts", force: :cascade do |t|
    t.string "name", null: false
    t.text "body"
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.bigint "byte_size", null: false
    t.string "checksum", null: false
    t.datetime "created_at", null: false
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "admin_themes", force: :cascade do |t|
    t.string "brand_name", default: "Admin"
    t.string "primary_color", default: "#6366f1"
    t.string "secondary_color", default: "#8b5cf6"
    t.string "surface_color", default: "#1a1a2e"
    t.string "background_color", default: "#0f0f1a"
    t.string "text_color", default: "#e2e8f0"
    t.string "sidebar_color", default: "#16162a"
    t.string "border_radius", default: "8px"
    t.string "font_family", default: "Inter, system-ui, sans-serif"
    t.string "color_mode", default: "system"
    t.boolean "enable_animations", default: true
    t.text "custom_css"
    t.integer "singleton_guard", default: 0, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.string "accent_font_family"
    t.index ["singleton_guard"], name: "index_admin_themes_on_singleton_guard", unique: true
  end

  create_table "affiliate_accounts", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "code", null: false
    t.string "status", default: "pending", null: false
    t.integer "commission_bps"
    t.integer "cookie_days", default: 30, null: false
    t.jsonb "application", default: {}, null: false
    t.string "payout_email"
    t.datetime "approved_at"
    t.integer "reviewed_by_id"
    t.text "review_note"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["code"], name: "index_affiliate_accounts_on_code", unique: true
    t.index ["status"], name: "index_affiliate_accounts_on_status"
    t.index ["user_id"], name: "index_affiliate_accounts_on_user_id", unique: true
  end

  create_table "affiliate_clicks", force: :cascade do |t|
    t.bigint "affiliate_account_id", null: false
    t.string "landing_path"
    t.string "referrer_host"
    t.string "visitor_hash"
    t.datetime "created_at", null: false
    t.index ["affiliate_account_id", "created_at"], name: "index_affiliate_clicks_on_account_and_created_at"
  end

  create_table "affiliate_commissions", force: :cascade do |t|
    t.bigint "affiliate_account_id", null: false
    t.integer "order_id", null: false
    t.decimal "base_amount", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "commission_bps", null: false
    t.decimal "amount", precision: 10, scale: 2, default: "0.0", null: false
    t.string "currency", null: false
    t.string "state", default: "pending", null: false
    t.string "void_reason"
    t.datetime "approvable_at"
    t.bigint "affiliate_payout_id"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["affiliate_account_id", "created_at"], name: "index_affiliate_commissions_on_account_and_created_at"
    t.index ["affiliate_payout_id"], name: "index_affiliate_commissions_on_affiliate_payout_id"
    t.index ["order_id"], name: "index_affiliate_commissions_on_order_id", unique: true
    t.index ["state", "approvable_at"], name: "index_affiliate_commissions_on_state_and_approvable_at"
  end

  create_table "affiliate_payouts", force: :cascade do |t|
    t.bigint "affiliate_account_id", null: false
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.string "currency", null: false
    t.string "reference"
    t.datetime "paid_at"
    t.text "note"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["affiliate_account_id"], name: "index_affiliate_payouts_on_affiliate_account_id"
  end

  create_table "affiliate_rate_counters", force: :cascade do |t|
    t.string "key", null: false
    t.datetime "window_started_at", null: false
    t.integer "hits", default: 0, null: false
    t.index ["key"], name: "index_affiliate_rate_counters_on_key", unique: true
    t.index ["window_started_at"], name: "index_affiliate_rate_counters_on_window_started_at"
  end

  create_table "app_feedback_rate_counters", force: :cascade do |t|
    t.string "key", null: false
    t.datetime "window_started_at", null: false
    t.integer "hits", default: 0, null: false
    t.index ["key"], name: "index_app_feedback_rate_counters_on_key", unique: true
    t.index ["window_started_at"], name: "index_app_feedback_rate_counters_on_window_started_at"
  end

  create_table "app_feedbacks", force: :cascade do |t|
    t.integer "user_id"
    t.string "install_id"
    t.string "email"
    t.string "kind", null: false
    t.integer "rating"
    t.string "moment"
    t.text "message"
    t.string "platform"
    t.string "os_version"
    t.string "device_model"
    t.string "app_version"
    t.string "build_number"
    t.string "channel"
    t.string "locale"
    t.jsonb "diagnostics"
    t.string "sentry_event_id"
    t.string "status", default: "new", null: false
    t.text "admin_note"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["install_id"], name: "index_app_feedbacks_on_install_id"
    t.index ["kind", "created_at"], name: "index_app_feedbacks_on_kind_and_created_at"
    t.index ["status", "created_at"], name: "index_app_feedbacks_on_status_and_created_at"
    t.index ["user_id"], name: "index_app_feedbacks_on_user_id"
  end

  create_table "app_settings", force: :cascade do |t|
    t.string "name"
    t.string "platform", default: "ios-android"
    t.string "version", default: "0.0.0", null: false
    t.string "build"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
  end

  create_table "contacts", force: :cascade do |t|
    t.integer "actor_id"
    t.string "full_name"
    t.text "email"
    t.text "phone"
    t.text "ip"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.string "visitor_token"
    t.string "name"
    t.bigint "user_id"
    t.datetime "last_seen_at"
    t.boolean "email_opt_in", default: false, null: false
    t.index ["last_seen_at"], name: "index_contacts_on_last_seen_at"
    t.index ["user_id"], name: "index_contacts_on_user_id"
    t.index ["visitor_token"], name: "index_contacts_on_visitor_token", unique: true
  end

  create_table "content_assets", force: :cascade do |t|
    t.string "alt_text", limit: 255
    t.string "tag", limit: 100
    t.string "original_filename", default: "", null: false
    t.string "content_type", default: "", null: false
    t.integer "byte_size", default: 0, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["created_at"], name: "index_content_assets_on_created_at"
    t.index ["tag"], name: "index_content_assets_on_tag"
  end

  create_table "favorites", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "variant_id", null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.boolean "is_public"
    t.index ["user_id", "variant_id"], name: "index_favorites_on_user_and_variant", unique: true
    t.index ["user_id"], name: "index_favorites_on_user_id"
    t.index ["variant_id"], name: "index_favorites_on_variant_id"
  end

  create_table "flipper_features", force: :cascade do |t|
    t.string "key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_flipper_features_on_key", unique: true
  end

  create_table "flipper_gates", force: :cascade do |t|
    t.string "feature_key", null: false
    t.string "key", null: false
    t.string "value"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feature_key", "key", "value"], name: "index_flipper_gates_on_feature_key_and_key_and_value", unique: true
  end

  create_table "friendly_id_slugs", id: :serial, force: :cascade do |t|
    t.string "slug", null: false
    t.integer "sluggable_id", null: false
    t.string "sluggable_type", limit: 50
    t.string "scope"
    t.datetime "created_at"
    t.datetime "deleted_at"
    t.index ["deleted_at"], name: "index_friendly_id_slugs_on_deleted_at"
    t.index ["slug", "sluggable_type", "scope"], name: "index_friendly_id_slugs_on_slug_and_sluggable_type_and_scope", unique: true
    t.index ["slug", "sluggable_type"], name: "index_friendly_id_slugs_on_slug_and_sluggable_type"
    t.index ["sluggable_id"], name: "index_friendly_id_slugs_on_sluggable_id"
    t.index ["sluggable_type"], name: "index_friendly_id_slugs_on_sluggable_type"
  end

  create_table "homepage_sections", force: :cascade do |t|
    t.string "title"
    t.string "section_type", null: false
    t.text "content"
    t.integer "position", null: false
    t.boolean "is_visible", default: true
    t.json "settings"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["is_visible"], name: "index_homepage_sections_on_is_visible"
    t.index ["position"], name: "index_homepage_sections_on_position"
    t.index ["section_type"], name: "index_homepage_sections_on_section_type"
  end

  create_table "live_stream_contacts", force: :cascade do |t|
    t.bigint "live_stream_id", null: false
    t.bigint "contact_id", null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["contact_id"], name: "index_live_stream_contacts_on_contact_id"
    t.index ["live_stream_id"], name: "index_live_stream_contacts_on_live_stream_id"
  end

  create_table "live_stream_likes", force: :cascade do |t|
    t.bigint "live_stream_id"
    t.bigint "user_id"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["live_stream_id"], name: "index_live_stream_likes_on_live_stream_id"
    t.index ["user_id"], name: "index_live_stream_likes_on_user_id"
  end

  create_table "live_stream_products", force: :cascade do |t|
    t.bigint "live_stream_id"
    t.bigint "product_id"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["live_stream_id"], name: "index_live_stream_products_on_live_stream_id"
    t.index ["product_id"], name: "index_live_stream_products_on_product_id"
  end

  create_table "live_streams", force: :cascade do |t|
    t.string "title"
    t.text "description"
    t.string "stream_url"
    t.string "stream_key"
    t.string "stream_id"
    t.text "playback_ids", default: [], array: true
    t.string "status"
    t.datetime "start_date"
    t.boolean "is_active"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.bigint "thread_table_id"
    t.bigint "actor_id"
  end

  create_table "menu_items", force: :cascade do |t|
    t.string "name", null: false
    t.string "url"
    t.string "item_class"
    t.string "item_id"
    t.string "item_target"
    t.integer "parent_id"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.boolean "is_visible"
    t.integer "menu_location_id"
  end

  create_table "menu_locations", force: :cascade do |t|
    t.string "title"
    t.string "location"
    t.boolean "is_visible"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
  end

  create_table "messages", force: :cascade do |t|
    t.boolean "is_received"
    t.boolean "is_read"
    t.integer "sentiment"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.string "sender_type"
    t.bigint "sender_id"
    t.string "receiver_type"
    t.bigint "receiver_id"
    t.bigint "thread_table_id"
    t.text "message"
    t.string "direction"
    t.string "channel"
    t.bigint "author_id"
    t.string "external_id"
    t.datetime "read_at"
    t.string "delivery_status"
    t.index ["author_id"], name: "index_messages_on_author_id"
    t.index ["external_id"], name: "index_messages_on_external_id"
    t.index ["receiver_type", "receiver_id"], name: "index_messages_on_receiver"
    t.index ["sender_type", "sender_id"], name: "index_messages_on_sender"
    t.index ["thread_table_id", "id"], name: "index_messages_on_thread_table_id_and_id"
    t.index ["thread_table_id"], name: "index_messages_on_thread_table_id"
  end

  create_table "push_notifications", force: :cascade do |t|
    t.string "title", null: false
    t.text "body", null: false
    t.string "notification_type", default: "custom"
    t.jsonb "data", default: {}
    t.string "target", default: "all"
    t.bigint "target_user_id"
    t.integer "sent_count", default: 0
    t.integer "error_count", default: 0
    t.text "errors_log"
    t.string "status", default: "draft"
    t.bigint "sent_by_id"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["notification_type"], name: "index_push_notifications_on_notification_type"
    t.index ["sent_by_id"], name: "index_push_notifications_on_sent_by_id"
    t.index ["status"], name: "index_push_notifications_on_status"
    t.index ["target"], name: "index_push_notifications_on_target"
  end

  create_table "push_subscriptions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "token", null: false
    t.string "platform", null: false
    t.string "device_name"
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["enabled"], name: "index_push_subscriptions_on_enabled"
    t.index ["platform"], name: "index_push_subscriptions_on_platform"
    t.index ["token"], name: "index_push_subscriptions_on_token", unique: true
    t.index ["user_id"], name: "index_push_subscriptions_on_user_id"
  end

  create_table "spree_addresses", id: :serial, force: :cascade do |t|
    t.string "firstname"
    t.string "lastname"
    t.string "address1"
    t.string "address2"
    t.string "city"
    t.string "zipcode"
    t.string "phone"
    t.string "state_name"
    t.string "alternative_phone"
    t.string "company"
    t.integer "state_id"
    t.integer "country_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id"
    t.datetime "deleted_at"
    t.string "label"
    t.index ["country_id"], name: "index_spree_addresses_on_country_id"
    t.index ["deleted_at"], name: "index_spree_addresses_on_deleted_at"
    t.index ["firstname"], name: "index_addresses_on_firstname"
    t.index ["lastname"], name: "index_addresses_on_lastname"
    t.index ["state_id"], name: "index_spree_addresses_on_state_id"
    t.index ["user_id"], name: "index_spree_addresses_on_user_id"
  end

  create_table "spree_adjustments", id: :serial, force: :cascade do |t|
    t.string "source_type"
    t.integer "source_id"
    t.string "adjustable_type"
    t.integer "adjustable_id"
    t.decimal "amount", precision: 10, scale: 2
    t.string "label"
    t.boolean "mandatory"
    t.boolean "eligible", default: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "state"
    t.integer "order_id", null: false
    t.boolean "included", default: false
    t.index ["adjustable_id", "adjustable_type"], name: "index_spree_adjustments_on_adjustable_id_and_adjustable_type"
    t.index ["eligible"], name: "index_spree_adjustments_on_eligible"
    t.index ["order_id"], name: "index_spree_adjustments_on_order_id"
    t.index ["source_id", "source_type"], name: "index_spree_adjustments_on_source_id_and_source_type"
  end

  create_table "spree_admin_native_app_versions", force: :cascade do |t|
    t.string "platform", null: false
    t.string "minimum_version"
    t.string "recommended_version"
    t.string "update_url"
    t.boolean "allow_ahead_of_store", default: false, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["platform"], name: "index_spree_admin_native_app_versions_on_platform", unique: true
  end

  create_table "spree_admin_native_devices", force: :cascade do |t|
    t.string "owner_type", null: false
    t.bigint "owner_id", null: false
    t.string "name", null: false
    t.string "platform"
    t.string "token_digest", null: false
    t.string "push_token"
    t.boolean "push_enabled", default: true, null: false
    t.datetime "last_used_at"
    t.datetime "revoked_at"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["owner_type", "owner_id"], name: "index_spree_admin_native_devices_on_owner"
    t.index ["token_digest"], name: "index_spree_admin_native_devices_on_token_digest", unique: true
  end

  create_table "spree_admin_native_pairings", force: :cascade do |t|
    t.string "owner_type", null: false
    t.bigint "owner_id", null: false
    t.string "code_digest", null: false
    t.datetime "expires_at", null: false
    t.datetime "used_at"
    t.bigint "device_id"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["code_digest"], name: "index_spree_admin_native_pairings_on_code_digest", unique: true
    t.index ["owner_type", "owner_id"], name: "index_spree_admin_native_pairings_on_owner"
  end

  create_table "spree_affiliate_commission_rules", id: :serial, force: :cascade do |t|
    t.integer "commission_rule_id"
    t.integer "affiliate_id"
    t.decimal "rate"
    t.decimal "fixed_commission"
    t.boolean "active", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active"], name: "index_spree_affiliate_commission_rules_on_active"
    t.index ["affiliate_id"], name: "index_spree_affiliate_commission_rules_on_affiliate_id"
    t.index ["commission_rule_id"], name: "index_spree_affiliate_commission_rules_on_commission_rule_id"
  end

  create_table "spree_affiliates", id: :serial, force: :cascade do |t|
    t.string "name"
    t.string "path"
    t.string "partial"
    t.string "layout"
    t.string "email"
    t.boolean "active", default: false
    t.string "activation_token"
    t.datetime "activated_at"
    t.index ["active"], name: "index_spree_affiliates_on_active"
    t.index ["email"], name: "index_spree_affiliates_on_email"
  end

  create_table "spree_affiliates_promotion_rules", id: :serial, force: :cascade do |t|
    t.integer "affiliate_id"
    t.integer "promotion_rule_id"
    t.index ["affiliate_id"], name: "index_spree_affiliates_promotion_rules_on_affiliate_id"
    t.index ["promotion_rule_id"], name: "index_spree_affiliates_promotion_rules_on_promotion_rule_id"
  end

  create_table "spree_assets", id: :serial, force: :cascade do |t|
    t.string "viewable_type"
    t.integer "viewable_id"
    t.integer "attachment_width"
    t.integer "attachment_height"
    t.integer "attachment_file_size"
    t.integer "position"
    t.string "attachment_content_type"
    t.string "attachment_file_name"
    t.string "type", limit: 75
    t.datetime "attachment_updated_at"
    t.text "alt"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["position"], name: "index_spree_assets_on_position"
    t.index ["viewable_id"], name: "index_assets_on_viewable_id"
    t.index ["viewable_type", "type"], name: "index_assets_on_viewable_type_and_type"
  end

  create_table "spree_calculators", id: :serial, force: :cascade do |t|
    t.string "type"
    t.string "calculable_type"
    t.integer "calculable_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "preferences"
    t.datetime "deleted_at"
    t.index ["calculable_id", "calculable_type"], name: "index_spree_calculators_on_calculable_id_and_calculable_type"
    t.index ["deleted_at"], name: "index_spree_calculators_on_deleted_at"
    t.index ["id", "type"], name: "index_spree_calculators_on_id_and_type"
  end

  create_table "spree_checks", force: :cascade do |t|
    t.bigint "payment_method_id"
    t.bigint "user_id"
    t.string "account_holder_name"
    t.string "account_holder_type"
    t.string "routing_number"
    t.string "account_number"
    t.string "account_type", default: "checking"
    t.string "status"
    t.string "last_digits"
    t.string "gateway_customer_profile_id"
    t.string "gateway_payment_profile_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at"
    t.index ["payment_method_id"], name: "index_spree_checks_on_payment_method_id"
    t.index ["user_id"], name: "index_spree_checks_on_user_id"
  end

  create_table "spree_commission_rules", id: :serial, force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.boolean "fixed_commission", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "spree_commission_transactions", id: :serial, force: :cascade do |t|
    t.integer "affiliate_id"
    t.integer "commission_id"
    t.decimal "amount"
    t.boolean "locked", default: false, null: false
    t.string "commissionable_type"
    t.integer "commissionable_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["affiliate_id"], name: "index_spree_commission_transactions_on_affiliate_id"
    t.index ["commission_id"], name: "index_spree_commission_transactions_on_commission_id"
  end

  create_table "spree_commissions", id: :serial, force: :cascade do |t|
    t.integer "affiliate_id"
    t.datetime "start_date"
    t.datetime "end_date"
    t.boolean "paid", default: false, null: false
    t.decimal "total"
    t.integer "transactions_count"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["affiliate_id"], name: "index_spree_commissions_on_affiliate_id"
    t.index ["end_date"], name: "index_spree_commissions_on_end_date"
    t.index ["start_date"], name: "index_spree_commissions_on_start_date"
  end

  create_table "spree_content_reports", force: :cascade do |t|
    t.integer "reporter_id"
    t.string "reportable_type", null: false
    t.bigint "reportable_id", null: false
    t.string "reason", null: false
    t.text "details"
    t.jsonb "snapshot", default: {}, null: false
    t.string "status", default: "open", null: false
    t.integer "resolved_by_id"
    t.datetime "resolved_at"
    t.text "resolution_note"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["reportable_type", "reportable_id"], name: "index_spree_content_reports_on_reportable"
    t.index ["reporter_id", "created_at"], name: "index_spree_content_reports_on_reporter_id_and_created_at"
    t.index ["status", "created_at"], name: "index_spree_content_reports_on_status_and_created_at"
  end

  create_table "spree_countries", id: :serial, force: :cascade do |t|
    t.string "iso_name"
    t.string "iso", null: false
    t.string "iso3", null: false
    t.string "name"
    t.integer "numcode"
    t.boolean "states_required", default: false
    t.datetime "updated_at"
    t.boolean "zipcode_required", default: true
    t.index "lower((iso_name)::text)", name: "index_spree_countries_on_lower_iso_name", unique: true
    t.index "lower((name)::text)", name: "index_spree_countries_on_lower_name", unique: true
    t.index ["iso"], name: "index_spree_countries_on_iso", unique: true
    t.index ["iso3"], name: "index_spree_countries_on_iso3", unique: true
  end

  create_table "spree_creator_accounts", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "revenue_share_bps", null: false
    t.string "payout_email"
    t.text "payout_notes"
    t.string "status", default: "active", null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["user_id"], name: "index_spree_creator_accounts_on_user_id", unique: true
  end

  create_table "spree_creator_applications", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "status", default: "pending", null: false
    t.string "display_name", null: false
    t.string "kinds", default: [], null: false, array: true
    t.jsonb "portfolio_links", default: [], null: false
    t.text "about"
    t.integer "reviewed_by_id"
    t.datetime "reviewed_at"
    t.text "review_note"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["status", "created_at"], name: "index_spree_creator_applications_on_status_and_created_at"
    t.index ["user_id"], name: "index_spree_creator_applications_on_user_id"
    t.index ["user_id"], name: "index_spree_creator_applications_one_pending", unique: true, where: "((status)::text = 'pending'::text)"
  end

  create_table "spree_creator_earnings", force: :cascade do |t|
    t.bigint "creator_account_id", null: false
    t.integer "order_id", null: false
    t.integer "line_item_id", null: false
    t.decimal "gross", precision: 10, scale: 2, null: false
    t.integer "share_bps", null: false
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.string "currency", null: false
    t.string "state", default: "pending", null: false
    t.datetime "payable_at", null: false
    t.bigint "creator_payout_id"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.decimal "refunded_gross", precision: 10, scale: 2, default: "0.0", null: false
    t.string "void_reason"
    t.index ["creator_account_id", "created_at"], name: "index_spree_creator_earnings_on_account_and_created_at"
    t.index ["creator_account_id"], name: "index_spree_creator_earnings_on_creator_account_id"
    t.index ["creator_payout_id"], name: "index_spree_creator_earnings_on_creator_payout_id"
    t.index ["line_item_id"], name: "index_spree_creator_earnings_on_line_item_id", unique: true
    t.index ["order_id"], name: "index_spree_creator_earnings_on_order_id"
    t.index ["state", "payable_at"], name: "index_spree_creator_earnings_on_state_and_payable_at"
  end

  create_table "spree_creator_payouts", force: :cascade do |t|
    t.bigint "creator_account_id", null: false
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.string "currency", null: false
    t.string "reference", null: false
    t.datetime "paid_at", null: false
    t.text "note"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["creator_account_id"], name: "index_spree_creator_payouts_on_creator_account_id"
  end

  create_table "spree_credit_cards", id: :serial, force: :cascade do |t|
    t.string "month"
    t.string "year"
    t.string "cc_type"
    t.string "last_digits"
    t.integer "address_id"
    t.string "gateway_customer_profile_id"
    t.string "gateway_payment_profile_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name"
    t.integer "user_id"
    t.integer "payment_method_id"
    t.boolean "default", default: false, null: false
    t.datetime "deleted_at"
    t.index ["address_id"], name: "index_spree_credit_cards_on_address_id"
    t.index ["deleted_at"], name: "index_spree_credit_cards_on_deleted_at"
    t.index ["payment_method_id"], name: "index_spree_credit_cards_on_payment_method_id"
    t.index ["user_id"], name: "index_spree_credit_cards_on_user_id"
  end

  create_table "spree_customer_returns", id: :serial, force: :cascade do |t|
    t.string "number"
    t.integer "stock_location_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["number"], name: "index_spree_customer_returns_on_number", unique: true
    t.index ["stock_location_id"], name: "index_spree_customer_returns_on_stock_location_id"
  end

  create_table "spree_digital_assets", force: :cascade do |t|
    t.integer "variant_id", null: false
    t.string "kind", null: false
    t.integer "version"
    t.string "status", default: "draft", null: false
    t.jsonb "manifest", default: {}, null: false
    t.bigint "byte_size", default: 0, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["variant_id", "status"], name: "index_spree_digital_assets_on_variant_id_and_status"
    t.index ["variant_id", "version"], name: "index_spree_digital_assets_on_variant_version", unique: true, where: "(version IS NOT NULL)"
    t.index ["variant_id"], name: "index_spree_digital_assets_on_variant_id"
  end

  create_table "spree_digital_links", id: :serial, force: :cascade do |t|
    t.integer "digital_id"
    t.integer "line_item_id"
    t.string "secret"
    t.integer "access_counter"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["digital_id"], name: "index_spree_digital_links_on_digital_id"
    t.index ["line_item_id"], name: "index_spree_digital_links_on_line_item_id"
    t.index ["secret"], name: "index_spree_digital_links_on_secret"
  end

  create_table "spree_digital_ownerships", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "variant_id", null: false
    t.string "source", null: false
    t.string "source_type"
    t.bigint "source_id"
    t.datetime "granted_at", null: false
    t.datetime "revoked_at"
    t.string "revoke_reason"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["source_type", "source_id"], name: "index_spree_digital_ownerships_on_source_type_and_source_id"
    t.index ["user_id", "variant_id"], name: "index_spree_digital_ownerships_active", unique: true, where: "(revoked_at IS NULL)"
    t.index ["user_id"], name: "index_spree_digital_ownerships_on_user_id"
    t.index ["variant_id"], name: "index_spree_digital_ownerships_on_variant_id"
  end

  create_table "spree_digitals", id: :serial, force: :cascade do |t|
    t.integer "variant_id"
    t.string "attachment_file_name"
    t.string "attachment_content_type"
    t.integer "attachment_file_size"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["variant_id"], name: "index_spree_digitals_on_variant_id"
  end

  create_table "spree_entitlements", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "key", null: false
    t.bigint "iap_transaction_id"
    t.datetime "starts_at"
    t.datetime "expires_at"
    t.boolean "active", default: false, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["iap_transaction_id"], name: "index_spree_entitlements_on_iap_transaction_id"
    t.index ["user_id", "key"], name: "index_spree_entitlements_on_user_id_and_key", unique: true
  end

  create_table "spree_gateways", id: :serial, force: :cascade do |t|
    t.string "type"
    t.string "name"
    t.text "description"
    t.boolean "active", default: true
    t.string "environment", default: "development"
    t.string "server", default: "test"
    t.boolean "test_mode", default: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "preferences"
    t.index ["active"], name: "index_spree_gateways_on_active"
    t.index ["test_mode"], name: "index_spree_gateways_on_test_mode"
  end

  create_table "spree_iap_account_tokens", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "token", null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["token"], name: "index_spree_iap_account_tokens_on_token", unique: true
    t.index ["user_id"], name: "index_spree_iap_account_tokens_on_user_id", unique: true
  end

  create_table "spree_iap_audit_logs", force: :cascade do |t|
    t.bigint "iap_transaction_id", null: false
    t.bigint "admin_user_id"
    t.string "action", null: false
    t.text "note"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["admin_user_id"], name: "index_spree_iap_audit_logs_on_admin_user_id"
    t.index ["iap_transaction_id"], name: "index_spree_iap_audit_logs_on_iap_transaction_id"
  end

  create_table "spree_iap_notifications", force: :cascade do |t|
    t.bigint "iap_transaction_id"
    t.string "platform", null: false
    t.string "notification_id", null: false
    t.string "notification_type"
    t.string "subtype"
    t.string "environment"
    t.text "signed_payload"
    t.jsonb "payload", default: {}, null: false
    t.datetime "processed_at"
    t.string "error"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["iap_transaction_id"], name: "index_spree_iap_notifications_on_iap_transaction_id"
    t.index ["platform", "notification_id"], name: "index_spree_iap_notifications_on_platform_notification", unique: true
  end

  create_table "spree_iap_products", force: :cascade do |t|
    t.bigint "store_id"
    t.string "platform", null: false
    t.string "product_id", null: false
    t.string "kind", default: "subscription", null: false
    t.string "entitlement"
    t.string "name"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["platform", "product_id"], name: "index_spree_iap_products_on_platform_product", unique: true
    t.index ["store_id"], name: "index_spree_iap_products_on_store_id"
  end

  create_table "spree_iap_transactions", force: :cascade do |t|
    t.bigint "user_id"
    t.bigint "iap_product_id"
    t.string "platform", null: false
    t.string "product_id", null: false
    t.string "transaction_id", null: false
    t.string "original_transaction_id", null: false
    t.string "order_id"
    t.string "environment", default: "production", null: false
    t.string "status", default: "active", null: false
    t.boolean "auto_renew"
    t.datetime "purchased_at"
    t.datetime "expires_at"
    t.datetime "grace_expires_at"
    t.datetime "revoked_at"
    t.string "revocation_reason"
    t.decimal "price", precision: 12, scale: 4
    t.string "currency"
    t.text "signed_payload"
    t.jsonb "payload", default: {}, null: false
    t.datetime "verified_at"
    t.datetime "acknowledged_at"
    t.datetime "admin_revoked_at"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.datetime "store_signed_at"
    t.string "account_token"
    t.index ["account_token"], name: "index_spree_iap_transactions_on_account_token"
    t.index ["created_at"], name: "index_spree_iap_transactions_on_created_at"
    t.index ["iap_product_id"], name: "index_spree_iap_transactions_on_iap_product_id"
    t.index ["platform", "original_transaction_id"], name: "index_spree_iap_transactions_on_platform_original"
    t.index ["platform", "transaction_id"], name: "index_spree_iap_transactions_on_platform_txn", unique: true
    t.index ["status"], name: "index_spree_iap_transactions_on_status"
    t.index ["user_id"], name: "index_spree_iap_transactions_on_user_id"
  end

  create_table "spree_inventory_units", id: :serial, force: :cascade do |t|
    t.string "state"
    t.integer "variant_id"
    t.integer "order_id"
    t.integer "shipment_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "pending", default: true
    t.integer "line_item_id"
    t.integer "quantity", default: 1
    t.integer "original_return_item_id"
    t.index ["line_item_id"], name: "index_spree_inventory_units_on_line_item_id"
    t.index ["order_id"], name: "index_inventory_units_on_order_id"
    t.index ["original_return_item_id"], name: "index_spree_inventory_units_on_original_return_item_id"
    t.index ["shipment_id"], name: "index_inventory_units_on_shipment_id"
    t.index ["variant_id"], name: "index_inventory_units_on_variant_id"
  end

  create_table "spree_line_items", id: :serial, force: :cascade do |t|
    t.integer "variant_id"
    t.integer "order_id"
    t.integer "quantity", null: false
    t.decimal "price", precision: 10, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "currency"
    t.decimal "cost_price", precision: 10, scale: 2
    t.integer "tax_category_id"
    t.decimal "adjustment_total", precision: 10, scale: 2, default: "0.0"
    t.decimal "additional_tax_total", precision: 10, scale: 2, default: "0.0"
    t.decimal "promo_total", precision: 10, scale: 2, default: "0.0"
    t.decimal "included_tax_total", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "pre_tax_amount", precision: 12, scale: 4, default: "0.0", null: false
    t.decimal "taxable_adjustment_total", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "non_taxable_adjustment_total", precision: 10, scale: 2, default: "0.0", null: false
    t.index ["order_id"], name: "index_spree_line_items_on_order_id"
    t.index ["tax_category_id"], name: "index_spree_line_items_on_tax_category_id"
    t.index ["variant_id"], name: "index_spree_line_items_on_variant_id"
  end

  create_table "spree_log_entries", id: :serial, force: :cascade do |t|
    t.string "source_type"
    t.integer "source_id"
    t.text "details"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["source_id", "source_type"], name: "index_spree_log_entries_on_source_id_and_source_type"
  end

  create_table "spree_loyalty_points_transactions", force: :cascade do |t|
    t.integer "loyalty_points"
    t.string "type"
    t.integer "user_id", null: false
    t.integer "source_id"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.string "source_type"
    t.integer "balance", default: 0, null: false
    t.string "comment"
    t.string "transaction_id"
    t.index ["source_type", "source_id"], name: "by_source"
    t.index ["type"], name: "index_spree_loyalty_points_transactions_on_type"
    t.index ["user_id"], name: "index_spree_loyalty_points_transactions_on_user_id"
  end

  create_table "spree_menu_items", force: :cascade do |t|
    t.string "name", null: false
    t.string "url"
    t.string "item_class"
    t.string "item_id"
    t.string "item_target"
    t.integer "parent_id"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
  end

  create_table "spree_oauth_access_grants", force: :cascade do |t|
    t.integer "resource_owner_id", null: false
    t.bigint "application_id", null: false
    t.string "token", null: false
    t.integer "expires_in", null: false
    t.text "redirect_uri", null: false
    t.datetime "created_at", null: false
    t.datetime "revoked_at"
    t.string "scopes"
    t.index ["application_id"], name: "index_spree_oauth_access_grants_on_application_id"
    t.index ["token"], name: "index_spree_oauth_access_grants_on_token", unique: true
  end

  create_table "spree_oauth_access_tokens", force: :cascade do |t|
    t.integer "resource_owner_id"
    t.bigint "application_id"
    t.string "token", null: false
    t.string "refresh_token"
    t.integer "expires_in"
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.string "scopes"
    t.string "previous_refresh_token", default: "", null: false
    t.index ["application_id"], name: "index_spree_oauth_access_tokens_on_application_id"
    t.index ["refresh_token"], name: "index_spree_oauth_access_tokens_on_refresh_token", unique: true
    t.index ["resource_owner_id"], name: "index_spree_oauth_access_tokens_on_resource_owner_id"
    t.index ["token"], name: "index_spree_oauth_access_tokens_on_token", unique: true
  end

  create_table "spree_oauth_applications", force: :cascade do |t|
    t.string "name", null: false
    t.string "uid", null: false
    t.string "secret", null: false
    t.text "redirect_uri", null: false
    t.string "scopes", default: "", null: false
    t.boolean "confidential", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["uid"], name: "index_spree_oauth_applications_on_uid", unique: true
  end

  create_table "spree_option_type_prototypes", id: :serial, force: :cascade do |t|
    t.integer "prototype_id"
    t.integer "option_type_id"
    t.index ["option_type_id"], name: "index_spree_option_type_prototypes_on_option_type_id"
    t.index ["prototype_id", "option_type_id"], name: "spree_option_type_prototypes_prototype_id_option_type_id", unique: true
    t.index ["prototype_id"], name: "index_spree_option_type_prototypes_on_prototype_id"
  end

  create_table "spree_option_types", id: :serial, force: :cascade do |t|
    t.string "name", limit: 100
    t.string "presentation", limit: 100
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "filterable", default: true, null: false
    t.index ["filterable"], name: "index_spree_option_types_on_filterable"
    t.index ["name"], name: "index_spree_option_types_on_name"
    t.index ["position"], name: "index_spree_option_types_on_position"
  end

  create_table "spree_option_value_variants", id: :serial, force: :cascade do |t|
    t.integer "variant_id"
    t.integer "option_value_id"
    t.index ["option_value_id"], name: "index_spree_option_value_variants_on_option_value_id"
    t.index ["variant_id", "option_value_id"], name: "index_option_values_variants_on_variant_id_and_option_value_id", unique: true
    t.index ["variant_id"], name: "index_spree_option_value_variants_on_variant_id"
  end

  create_table "spree_option_values", id: :serial, force: :cascade do |t|
    t.integer "position"
    t.string "name"
    t.string "presentation"
    t.integer "option_type_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_spree_option_values_on_name"
    t.index ["option_type_id"], name: "index_spree_option_values_on_option_type_id"
    t.index ["position"], name: "index_spree_option_values_on_position"
  end

  create_table "spree_order_promotions", id: :serial, force: :cascade do |t|
    t.integer "order_id"
    t.integer "promotion_id"
    t.index ["order_id"], name: "index_spree_order_promotions_on_order_id"
    t.index ["promotion_id", "order_id"], name: "index_spree_order_promotions_on_promotion_id_and_order_id"
    t.index ["promotion_id"], name: "index_spree_order_promotions_on_promotion_id"
  end

  create_table "spree_orders", id: :serial, force: :cascade do |t|
    t.string "number", limit: 32
    t.decimal "item_total", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "total", precision: 10, scale: 2, default: "0.0", null: false
    t.string "state"
    t.decimal "adjustment_total", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "user_id"
    t.datetime "completed_at"
    t.integer "bill_address_id"
    t.integer "ship_address_id"
    t.decimal "payment_total", precision: 10, scale: 2, default: "0.0"
    t.string "shipment_state"
    t.string "payment_state"
    t.string "email"
    t.text "special_instructions"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "currency"
    t.string "last_ip_address"
    t.integer "created_by_id"
    t.decimal "shipment_total", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "additional_tax_total", precision: 10, scale: 2, default: "0.0"
    t.decimal "promo_total", precision: 10, scale: 2, default: "0.0"
    t.string "channel", default: "spree"
    t.decimal "included_tax_total", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "item_count", default: 0
    t.integer "approver_id"
    t.datetime "approved_at"
    t.boolean "confirmation_delivered", default: false
    t.boolean "considered_risky", default: false
    t.string "token"
    t.datetime "canceled_at"
    t.integer "canceler_id"
    t.integer "store_id"
    t.integer "state_lock_version", default: 0, null: false
    t.decimal "taxable_adjustment_total", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "non_taxable_adjustment_total", precision: 10, scale: 2, default: "0.0", null: false
    t.boolean "store_owner_notification_delivered"
    t.integer "affiliate_id"
    t.datetime "paid_at"
    t.bigint "affiliate_account_id"
    t.datetime "affiliate_attributed_at"
    t.index ["affiliate_account_id"], name: "index_spree_orders_on_affiliate_account_id"
    t.index ["affiliate_id"], name: "index_spree_orders_on_affiliate_id"
    t.index ["approver_id"], name: "index_spree_orders_on_approver_id"
    t.index ["bill_address_id"], name: "index_spree_orders_on_bill_address_id"
    t.index ["canceler_id"], name: "index_spree_orders_on_canceler_id"
    t.index ["completed_at"], name: "index_spree_orders_on_completed_at"
    t.index ["confirmation_delivered"], name: "index_spree_orders_on_confirmation_delivered"
    t.index ["considered_risky"], name: "index_spree_orders_on_considered_risky"
    t.index ["created_by_id"], name: "index_spree_orders_on_created_by_id"
    t.index ["number"], name: "index_spree_orders_on_number", unique: true
    t.index ["ship_address_id"], name: "index_spree_orders_on_ship_address_id"
    t.index ["store_id"], name: "index_spree_orders_on_store_id"
    t.index ["token"], name: "index_spree_orders_on_token"
    t.index ["user_id", "created_by_id"], name: "index_spree_orders_on_user_id_and_created_by_id"
  end

  create_table "spree_pages", id: :serial, force: :cascade do |t|
    t.string "title"
    t.text "body"
    t.string "slug"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "show_in_header", default: false, null: false
    t.string "foreign_link"
    t.integer "position", default: 1, null: false
    t.boolean "visible", default: true
    t.string "meta_keywords"
    t.string "meta_description"
    t.string "layout"
    t.boolean "show_in_sidebar", default: false, null: false
    t.string "meta_title"
    t.boolean "render_layout_as_partial", default: false
    t.boolean "show_in_footer", default: false, null: false
    t.index ["slug"], name: "index_spree_pages_on_slug"
  end

  create_table "spree_pages_stores", id: false, force: :cascade do |t|
    t.integer "store_id"
    t.integer "page_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["page_id"], name: "index_spree_pages_stores_on_page_id"
    t.index ["store_id"], name: "index_spree_pages_stores_on_store_id"
  end

  create_table "spree_payment_capture_events", id: :serial, force: :cascade do |t|
    t.decimal "amount", precision: 10, scale: 2, default: "0.0"
    t.integer "payment_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["payment_id"], name: "index_spree_payment_capture_events_on_payment_id"
  end

  create_table "spree_payment_methods", id: :serial, force: :cascade do |t|
    t.string "type"
    t.string "name"
    t.text "description"
    t.boolean "active", default: true
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "display_on", default: "both"
    t.boolean "auto_capture"
    t.text "preferences"
    t.integer "position", default: 0
    t.index ["id", "type"], name: "index_spree_payment_methods_on_id_and_type"
    t.index ["id"], name: "index_spree_payment_methods_on_id"
  end

  create_table "spree_payment_methods_stores", id: false, force: :cascade do |t|
    t.bigint "payment_method_id"
    t.bigint "store_id"
    t.index ["payment_method_id", "store_id"], name: "payment_mentod_id_store_id_unique_index", unique: true
    t.index ["payment_method_id"], name: "index_spree_payment_methods_stores_on_payment_method_id"
    t.index ["store_id"], name: "index_spree_payment_methods_stores_on_store_id"
  end

  create_table "spree_payments", id: :serial, force: :cascade do |t|
    t.decimal "amount", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "order_id"
    t.string "source_type"
    t.integer "source_id"
    t.integer "payment_method_id"
    t.string "state"
    t.string "response_code"
    t.string "avs_response"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "number"
    t.string "cvv_response_code"
    t.string "cvv_response_message"
    t.string "intent_client_key"
    t.index ["number"], name: "index_spree_payments_on_number", unique: true
    t.index ["order_id"], name: "index_spree_payments_on_order_id"
    t.index ["payment_method_id"], name: "index_spree_payments_on_payment_method_id"
    t.index ["source_id", "source_type"], name: "index_spree_payments_on_source_id_and_source_type"
  end

  create_table "spree_preferences", id: :serial, force: :cascade do |t|
    t.text "value"
    t.string "key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_spree_preferences_on_key", unique: true
  end

  create_table "spree_prices", id: :serial, force: :cascade do |t|
    t.integer "variant_id", null: false
    t.decimal "amount", precision: 10, scale: 2
    t.string "currency"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "compare_at_amount", precision: 10, scale: 2
    t.decimal "wholesale_price", precision: 10, scale: 2
    t.index ["deleted_at"], name: "index_spree_prices_on_deleted_at"
    t.index ["variant_id", "currency"], name: "index_spree_prices_on_variant_id_and_currency"
    t.index ["variant_id"], name: "index_spree_prices_on_variant_id"
  end

  create_table "spree_product_answers", force: :cascade do |t|
    t.bigint "question_id", null: false
    t.integer "user_id"
    t.text "body", null: false
    t.string "display_name", null: false
    t.boolean "official", default: false, null: false
    t.boolean "verified_buyer", default: false, null: false
    t.string "status", default: "pending", null: false
    t.integer "helpful_count", default: 0, null: false
    t.datetime "published_at"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["question_id"], name: "index_spree_product_answers_on_question_id"
    t.index ["user_id"], name: "index_spree_product_answers_on_user_id"
  end

  create_table "spree_product_option_types", id: :serial, force: :cascade do |t|
    t.integer "position"
    t.integer "product_id"
    t.integer "option_type_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["option_type_id"], name: "index_spree_product_option_types_on_option_type_id"
    t.index ["position"], name: "index_spree_product_option_types_on_position"
    t.index ["product_id"], name: "index_spree_product_option_types_on_product_id"
  end

  create_table "spree_product_promotion_rules", id: :serial, force: :cascade do |t|
    t.integer "product_id"
    t.integer "promotion_rule_id"
    t.index ["product_id"], name: "index_products_promotion_rules_on_product_id"
    t.index ["promotion_rule_id", "product_id"], name: "index_products_promotion_rules_on_promotion_rule_and_product"
  end

  create_table "spree_product_properties", id: :serial, force: :cascade do |t|
    t.string "value"
    t.integer "product_id"
    t.integer "property_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "position", default: 0
    t.boolean "show_property", default: true
    t.index ["position"], name: "index_spree_product_properties_on_position"
    t.index ["product_id"], name: "index_product_properties_on_product_id"
    t.index ["property_id"], name: "index_spree_product_properties_on_property_id"
  end

  create_table "spree_product_questions", force: :cascade do |t|
    t.integer "product_id", null: false
    t.integer "user_id"
    t.text "body", null: false
    t.string "display_name", null: false
    t.string "status", default: "pending", null: false
    t.integer "answers_count", default: 0, null: false
    t.datetime "published_at"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["product_id", "status"], name: "index_spree_product_questions_on_product_id_and_status"
    t.index ["user_id"], name: "index_spree_product_questions_on_user_id"
  end

  create_table "spree_product_videos", force: :cascade do |t|
    t.integer "product_id", null: false
    t.integer "position"
    t.string "alt"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["product_id"], name: "index_spree_product_videos_on_product_id"
  end

  create_table "spree_products", id: :serial, force: :cascade do |t|
    t.string "name", default: "", null: false
    t.text "description"
    t.datetime "available_on"
    t.datetime "deleted_at"
    t.string "slug"
    t.text "meta_description"
    t.string "meta_keywords"
    t.integer "tax_category_id"
    t.integer "shipping_category_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "promotionable", default: true
    t.string "meta_title"
    t.datetime "discontinue_on"
    t.integer "creator_id"
    t.string "review_state"
    t.text "review_note"
    t.datetime "submitted_at"
    t.decimal "avg_rating", precision: 3, scale: 2, default: "0.0", null: false
    t.integer "reviews_count", default: 0, null: false
    t.decimal "all_avg_rating", precision: 3, scale: 2, default: "0.0", null: false
    t.integer "all_reviews_count", default: 0, null: false
    t.index ["available_on"], name: "index_spree_products_on_available_on"
    t.index ["avg_rating"], name: "index_spree_products_on_avg_rating"
    t.index ["creator_id"], name: "index_spree_products_on_creator_id"
    t.index ["deleted_at"], name: "index_spree_products_on_deleted_at"
    t.index ["discontinue_on"], name: "index_spree_products_on_discontinue_on"
    t.index ["name"], name: "index_spree_products_on_name"
    t.index ["review_state"], name: "index_spree_products_on_review_state"
    t.index ["reviews_count"], name: "index_spree_products_on_reviews_count"
    t.index ["shipping_category_id"], name: "index_spree_products_on_shipping_category_id"
    t.index ["slug"], name: "index_spree_products_on_slug", unique: true
    t.index ["tax_category_id"], name: "index_spree_products_on_tax_category_id"
  end

  create_table "spree_products_taxons", id: :serial, force: :cascade do |t|
    t.integer "product_id"
    t.integer "taxon_id"
    t.integer "position"
    t.index ["position"], name: "index_spree_products_taxons_on_position"
    t.index ["product_id", "taxon_id"], name: "index_spree_products_taxons_on_product_id_and_taxon_id", unique: true
    t.index ["product_id"], name: "index_spree_products_taxons_on_product_id"
    t.index ["taxon_id"], name: "index_spree_products_taxons_on_taxon_id"
  end

  create_table "spree_profile_rate_counters", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "action", null: false
    t.datetime "window_started_at", null: false
    t.integer "hits", default: 0, null: false
    t.index ["user_id", "action"], name: "index_spree_profile_rate_counters_on_user_id_and_action", unique: true
  end

  create_table "spree_promotion_action_line_items", id: :serial, force: :cascade do |t|
    t.integer "promotion_action_id"
    t.integer "variant_id"
    t.integer "quantity", default: 1
    t.index ["promotion_action_id"], name: "index_spree_promotion_action_line_items_on_promotion_action_id"
    t.index ["variant_id"], name: "index_spree_promotion_action_line_items_on_variant_id"
  end

  create_table "spree_promotion_actions", id: :serial, force: :cascade do |t|
    t.integer "promotion_id"
    t.integer "position"
    t.string "type"
    t.datetime "deleted_at"
    t.index ["deleted_at"], name: "index_spree_promotion_actions_on_deleted_at"
    t.index ["id", "type"], name: "index_spree_promotion_actions_on_id_and_type"
    t.index ["promotion_id"], name: "index_spree_promotion_actions_on_promotion_id"
  end

  create_table "spree_promotion_categories", id: :serial, force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "code"
  end

  create_table "spree_promotion_codes", id: :serial, force: :cascade do |t|
    t.integer "promotion_id"
    t.string "code"
    t.integer "user_id"
    t.boolean "used", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "spree_promotion_rule_taxons", id: :serial, force: :cascade do |t|
    t.integer "taxon_id"
    t.integer "promotion_rule_id"
    t.index ["promotion_rule_id"], name: "index_spree_promotion_rule_taxons_on_promotion_rule_id"
    t.index ["taxon_id"], name: "index_spree_promotion_rule_taxons_on_taxon_id"
  end

  create_table "spree_promotion_rule_users", id: :serial, force: :cascade do |t|
    t.integer "user_id"
    t.integer "promotion_rule_id"
    t.index ["promotion_rule_id"], name: "index_promotion_rules_users_on_promotion_rule_id"
    t.index ["user_id", "promotion_rule_id"], name: "index_promotion_rules_users_on_user_id_and_promotion_rule_id"
  end

  create_table "spree_promotion_rules", id: :serial, force: :cascade do |t|
    t.integer "promotion_id"
    t.integer "user_id"
    t.integer "product_group_id"
    t.string "type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "code"
    t.text "preferences"
    t.index ["product_group_id"], name: "index_promotion_rules_on_product_group_id"
    t.index ["promotion_id"], name: "index_spree_promotion_rules_on_promotion_id"
    t.index ["user_id"], name: "index_promotion_rules_on_user_id"
  end

  create_table "spree_promotions", id: :serial, force: :cascade do |t|
    t.string "description"
    t.datetime "expires_at"
    t.datetime "starts_at"
    t.string "name"
    t.string "type"
    t.integer "usage_limit"
    t.string "match_policy", default: "all"
    t.string "code"
    t.boolean "advertise", default: false
    t.string "path"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "promotion_category_id"
    t.index ["advertise"], name: "index_spree_promotions_on_advertise"
    t.index ["code"], name: "index_spree_promotions_on_code", unique: true
    t.index ["expires_at"], name: "index_spree_promotions_on_expires_at"
    t.index ["id", "type"], name: "index_spree_promotions_on_id_and_type"
    t.index ["promotion_category_id"], name: "index_spree_promotions_on_promotion_category_id"
    t.index ["starts_at"], name: "index_spree_promotions_on_starts_at"
  end

  create_table "spree_properties", id: :serial, force: :cascade do |t|
    t.string "name"
    t.string "presentation", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_spree_properties_on_name"
  end

  create_table "spree_property_prototypes", id: :serial, force: :cascade do |t|
    t.integer "prototype_id"
    t.integer "property_id"
    t.index ["property_id"], name: "index_spree_property_prototypes_on_property_id"
    t.index ["prototype_id", "property_id"], name: "index_property_prototypes_on_prototype_id_and_property_id", unique: true
    t.index ["prototype_id"], name: "index_spree_property_prototypes_on_prototype_id"
  end

  create_table "spree_prototype_taxons", id: :serial, force: :cascade do |t|
    t.integer "taxon_id"
    t.integer "prototype_id"
    t.index ["prototype_id", "taxon_id"], name: "index_spree_prototype_taxons_on_prototype_id_and_taxon_id"
    t.index ["prototype_id"], name: "index_spree_prototype_taxons_on_prototype_id"
    t.index ["taxon_id"], name: "index_spree_prototype_taxons_on_taxon_id"
  end

  create_table "spree_prototypes", id: :serial, force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "spree_referrals", id: :serial, force: :cascade do |t|
    t.string "code"
    t.integer "user_id"
    t.index ["user_id"], name: "index_spree_referrals_on_user_id"
  end

  create_table "spree_referred_records", id: :serial, force: :cascade do |t|
    t.integer "user_id"
    t.integer "referral_id"
    t.integer "affiliate_id"
    t.integer "store_credit_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["store_credit_id"], name: "index_spree_referred_records_on_store_credit_id"
    t.index ["user_id", "referral_id", "affiliate_id"], name: "index_spree_referred_record_on_u_r_a"
  end

  create_table "spree_refund_reasons", id: :serial, force: :cascade do |t|
    t.string "name"
    t.boolean "active", default: true
    t.boolean "mutable", default: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_spree_refund_reasons_on_lower_name", unique: true
  end

  create_table "spree_refunds", id: :serial, force: :cascade do |t|
    t.integer "payment_id"
    t.decimal "amount", precision: 10, scale: 2, default: "0.0", null: false
    t.string "transaction_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "refund_reason_id"
    t.integer "reimbursement_id"
    t.index ["payment_id"], name: "index_spree_refunds_on_payment_id"
    t.index ["refund_reason_id"], name: "index_refunds_on_refund_reason_id"
    t.index ["reimbursement_id"], name: "index_spree_refunds_on_reimbursement_id"
  end

  create_table "spree_reimbursement_credits", id: :serial, force: :cascade do |t|
    t.decimal "amount", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "reimbursement_id"
    t.integer "creditable_id"
    t.string "creditable_type"
    t.index ["creditable_id", "creditable_type"], name: "index_reimbursement_credits_on_creditable_id_and_type"
    t.index ["reimbursement_id"], name: "index_spree_reimbursement_credits_on_reimbursement_id"
  end

  create_table "spree_reimbursement_types", id: :serial, force: :cascade do |t|
    t.string "name"
    t.boolean "active", default: true
    t.boolean "mutable", default: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "type"
    t.index "lower((name)::text)", name: "index_spree_reimbursement_types_on_lower_name", unique: true
    t.index ["type"], name: "index_spree_reimbursement_types_on_type"
  end

  create_table "spree_reimbursements", id: :serial, force: :cascade do |t|
    t.string "number"
    t.string "reimbursement_status"
    t.integer "customer_return_id"
    t.integer "order_id"
    t.decimal "total", precision: 10, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_return_id"], name: "index_spree_reimbursements_on_customer_return_id"
    t.index ["number"], name: "index_spree_reimbursements_on_number", unique: true
    t.index ["order_id"], name: "index_spree_reimbursements_on_order_id"
  end

  create_table "spree_return_authorization_reasons", id: :serial, force: :cascade do |t|
    t.string "name"
    t.boolean "active", default: true
    t.boolean "mutable", default: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_spree_return_authorization_reasons_on_lower_name", unique: true
  end

  create_table "spree_return_authorizations", id: :serial, force: :cascade do |t|
    t.string "number"
    t.string "state"
    t.integer "order_id"
    t.text "memo"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "stock_location_id"
    t.integer "return_authorization_reason_id"
    t.integer "loyalty_points", default: 0, null: false
    t.string "loyalty_points_transaction_type"
    t.index ["number"], name: "index_spree_return_authorizations_on_number", unique: true
    t.index ["order_id"], name: "index_spree_return_authorizations_on_order_id"
    t.index ["return_authorization_reason_id"], name: "index_return_authorizations_on_return_authorization_reason_id"
    t.index ["stock_location_id"], name: "index_spree_return_authorizations_on_stock_location_id"
  end

  create_table "spree_return_items", id: :serial, force: :cascade do |t|
    t.integer "return_authorization_id"
    t.integer "inventory_unit_id"
    t.integer "exchange_variant_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "pre_tax_amount", precision: 12, scale: 4, default: "0.0", null: false
    t.decimal "included_tax_total", precision: 12, scale: 4, default: "0.0", null: false
    t.decimal "additional_tax_total", precision: 12, scale: 4, default: "0.0", null: false
    t.string "reception_status"
    t.string "acceptance_status"
    t.integer "customer_return_id"
    t.integer "reimbursement_id"
    t.text "acceptance_status_errors"
    t.integer "preferred_reimbursement_type_id"
    t.integer "override_reimbursement_type_id"
    t.boolean "resellable", default: true, null: false
    t.index ["customer_return_id"], name: "index_return_items_on_customer_return_id"
    t.index ["exchange_variant_id"], name: "index_spree_return_items_on_exchange_variant_id"
    t.index ["inventory_unit_id"], name: "index_spree_return_items_on_inventory_unit_id"
    t.index ["override_reimbursement_type_id"], name: "index_spree_return_items_on_override_reimbursement_type_id"
    t.index ["preferred_reimbursement_type_id"], name: "index_spree_return_items_on_preferred_reimbursement_type_id"
    t.index ["reimbursement_id"], name: "index_spree_return_items_on_reimbursement_id"
    t.index ["return_authorization_id"], name: "index_spree_return_items_on_return_authorization_id"
  end

  create_table "spree_review_attributes", force: :cascade do |t|
    t.string "key", null: false
    t.string "label", null: false
    t.string "kind", default: "scale", null: false
    t.string "low_label"
    t.string "high_label"
    t.string "applies_to", default: "product", null: false
    t.integer "position"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["key"], name: "index_spree_review_attributes_on_key", unique: true
  end

  create_table "spree_review_attributes_taxons", id: false, force: :cascade do |t|
    t.bigint "review_attribute_id", null: false
    t.integer "taxon_id", null: false
    t.index ["review_attribute_id", "taxon_id"], name: "index_spree_review_attribute_taxons_unique", unique: true
    t.index ["taxon_id"], name: "index_spree_review_attributes_taxons_on_taxon_id"
  end

  create_table "spree_review_point_awards", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "product_id", null: false
    t.bigint "review_id"
    t.integer "points", default: 0, null: false
    t.datetime "awarded_at", null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["product_id"], name: "index_spree_review_point_awards_on_product_id"
    t.index ["review_id"], name: "index_spree_review_point_awards_on_review_id"
    t.index ["user_id", "product_id"], name: "index_spree_review_point_awards_unique", unique: true
  end

  create_table "spree_review_requests", force: :cascade do |t|
    t.integer "order_id", null: false
    t.integer "user_id"
    t.string "email", null: false
    t.string "token_digest"
    t.string "status", default: "scheduled", null: false
    t.datetime "send_after", null: false
    t.datetime "sent_at"
    t.datetime "reminded_at"
    t.datetime "opened_at"
    t.datetime "completed_at"
    t.datetime "expires_at"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["order_id"], name: "index_spree_review_requests_on_order_id", unique: true
    t.index ["status", "send_after"], name: "index_spree_review_requests_on_status_and_send_after"
    t.index ["token_digest"], name: "index_spree_review_requests_on_token_digest", unique: true
    t.index ["user_id"], name: "index_spree_review_requests_on_user_id"
  end

  create_table "spree_review_settings", force: :cascade do |t|
    t.integer "singleton_guard", default: 0, null: false
    t.boolean "enabled", default: false, null: false
    t.boolean "store_reviews_enabled", default: false, null: false
    t.boolean "questions_enabled", default: false, null: false
    t.boolean "auto_publish", default: true, null: false
    t.boolean "photos_require_approval", default: true, null: false
    t.integer "request_delay_days", default: 7, null: false
    t.integer "international_request_delay_days", default: 10, null: false
    t.integer "reminder_delay_days", default: 7, null: false
    t.integer "request_expiry_days", default: 60, null: false
    t.integer "points_per_review", default: 50, null: false
    t.integer "points_photo_bonus", default: 50, null: false
    t.boolean "ai_summary_enabled", default: false, null: false
    t.integer "ai_summary_min_reviews", default: 5, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["singleton_guard"], name: "index_spree_review_settings_on_singleton_guard", unique: true
  end

  create_table "spree_review_stats", force: :cascade do |t|
    t.string "reviewable_type", null: false
    t.integer "reviewable_id", null: false
    t.string "scope", null: false
    t.decimal "average", precision: 3, scale: 2, default: "0.0", null: false
    t.integer "ratings_count", default: 0, null: false
    t.integer "reviews_count", default: 0, null: false
    t.integer "photos_count", default: 0, null: false
    t.jsonb "histogram", default: {}, null: false
    t.jsonb "attribute_averages", default: {}, null: false
    t.jsonb "ai_summary"
    t.integer "ai_summary_review_count"
    t.datetime "ai_summary_generated_at"
    t.boolean "ai_summary_hidden", default: false, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["reviewable_type", "reviewable_id", "scope"], name: "index_spree_review_stats_unique", unique: true
  end

  create_table "spree_review_votes", force: :cascade do |t|
    t.bigint "review_id", null: false
    t.integer "user_id"
    t.string "voter_key", null: false
    t.boolean "helpful", null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["review_id", "voter_key"], name: "index_spree_review_votes_on_review_id_and_voter_key", unique: true
    t.index ["user_id"], name: "index_spree_review_votes_on_user_id"
  end

  create_table "spree_reviews", force: :cascade do |t|
    t.string "reviewable_type", null: false
    t.integer "reviewable_id", null: false
    t.integer "variant_id"
    t.integer "user_id"
    t.integer "order_id"
    t.integer "line_item_id"
    t.bigint "review_request_id"
    t.integer "rating", null: false
    t.string "title", limit: 120
    t.text "body"
    t.jsonb "attribute_ratings", default: {}, null: false
    t.string "status", default: "pending", null: false
    t.string "moderation_reason"
    t.integer "moderated_by_id"
    t.datetime "moderated_at"
    t.boolean "verified_purchase", default: true, null: false
    t.boolean "incentivized", default: false, null: false
    t.datetime "points_awarded_at"
    t.string "source", default: "web", null: false
    t.string "channel", default: "retail", null: false
    t.string "display_name", null: false
    t.string "locale"
    t.integer "helpful_count", default: 0, null: false
    t.integer "unhelpful_count", default: 0, null: false
    t.integer "reports_count", default: 0, null: false
    t.text "reply_body"
    t.integer "reply_author_id"
    t.datetime "replied_at"
    t.datetime "published_at"
    t.datetime "edited_at"
    t.string "ip_hash"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["line_item_id"], name: "index_spree_reviews_on_line_item_id"
    t.index ["order_id", "reviewable_type", "reviewable_id"], name: "index_spree_reviews_one_per_order", unique: true, where: "(order_id IS NOT NULL)"
    t.index ["order_id"], name: "index_spree_reviews_on_order_id"
    t.index ["review_request_id"], name: "index_spree_reviews_on_review_request_id"
    t.index ["reviewable_type", "reviewable_id", "status", "channel"], name: "index_spree_reviews_on_reviewable_status_channel"
    t.index ["status", "created_at"], name: "index_spree_reviews_on_status_and_created_at"
    t.index ["user_id", "reviewable_type", "reviewable_id"], name: "index_spree_reviews_one_per_user", unique: true, where: "(user_id IS NOT NULL)"
    t.index ["user_id"], name: "index_spree_reviews_on_user_id"
    t.index ["variant_id"], name: "index_spree_reviews_on_variant_id"
    t.check_constraint "(rating >= 1) AND (rating <= 5)", name: "spree_reviews_rating_range"
  end

  create_table "spree_role_users", id: :serial, force: :cascade do |t|
    t.integer "role_id"
    t.integer "user_id"
    t.index ["role_id"], name: "index_spree_role_users_on_role_id"
    t.index ["user_id"], name: "index_spree_role_users_on_user_id"
  end

  create_table "spree_roles", id: :serial, force: :cascade do |t|
    t.string "name"
    t.index "lower((name)::text)", name: "index_spree_roles_on_lower_name", unique: true
  end

  create_table "spree_shipments", id: :serial, force: :cascade do |t|
    t.string "tracking"
    t.string "number"
    t.decimal "cost", precision: 10, scale: 2, default: "0.0"
    t.datetime "shipped_at"
    t.integer "order_id"
    t.integer "address_id"
    t.string "state"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "stock_location_id"
    t.decimal "adjustment_total", precision: 10, scale: 2, default: "0.0"
    t.decimal "additional_tax_total", precision: 10, scale: 2, default: "0.0"
    t.decimal "promo_total", precision: 10, scale: 2, default: "0.0"
    t.decimal "included_tax_total", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "pre_tax_amount", precision: 12, scale: 4, default: "0.0", null: false
    t.decimal "taxable_adjustment_total", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "non_taxable_adjustment_total", precision: 10, scale: 2, default: "0.0", null: false
    t.index ["address_id"], name: "index_spree_shipments_on_address_id"
    t.index ["number"], name: "index_spree_shipments_on_number", unique: true
    t.index ["order_id"], name: "index_spree_shipments_on_order_id"
    t.index ["stock_location_id"], name: "index_spree_shipments_on_stock_location_id"
  end

  create_table "spree_shipping_categories", id: :serial, force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_spree_shipping_categories_on_name"
  end

  create_table "spree_shipping_method_categories", id: :serial, force: :cascade do |t|
    t.integer "shipping_method_id", null: false
    t.integer "shipping_category_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["shipping_category_id", "shipping_method_id"], name: "unique_spree_shipping_method_categories", unique: true
    t.index ["shipping_category_id"], name: "index_spree_shipping_method_categories_on_shipping_category_id"
    t.index ["shipping_method_id"], name: "index_spree_shipping_method_categories_on_shipping_method_id"
  end

  create_table "spree_shipping_method_zones", id: :serial, force: :cascade do |t|
    t.integer "shipping_method_id"
    t.integer "zone_id"
    t.index ["shipping_method_id"], name: "index_spree_shipping_method_zones_on_shipping_method_id"
    t.index ["zone_id"], name: "index_spree_shipping_method_zones_on_zone_id"
  end

  create_table "spree_shipping_methods", id: :serial, force: :cascade do |t|
    t.string "name"
    t.string "display_on"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "tracking_url"
    t.string "admin_name"
    t.integer "tax_category_id"
    t.string "code"
    t.index ["deleted_at"], name: "index_spree_shipping_methods_on_deleted_at"
    t.index ["tax_category_id"], name: "index_spree_shipping_methods_on_tax_category_id"
  end

  create_table "spree_shipping_rates", id: :serial, force: :cascade do |t|
    t.integer "shipment_id"
    t.integer "shipping_method_id"
    t.boolean "selected", default: false
    t.decimal "cost", precision: 8, scale: 2, default: "0.0"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "tax_rate_id"
    t.index ["selected"], name: "index_spree_shipping_rates_on_selected"
    t.index ["shipment_id", "shipping_method_id"], name: "spree_shipping_rates_join_index", unique: true
    t.index ["shipment_id"], name: "index_spree_shipping_rates_on_shipment_id"
    t.index ["shipping_method_id"], name: "index_spree_shipping_rates_on_shipping_method_id"
    t.index ["tax_rate_id"], name: "index_spree_shipping_rates_on_tax_rate_id"
  end

  create_table "spree_skrill_transactions", id: :serial, force: :cascade do |t|
    t.string "email"
    t.float "amount"
    t.string "currency"
    t.integer "transaction_id"
    t.integer "customer_id"
    t.string "payment_type"
    t.datetime "created_at"
    t.datetime "updated_at"
  end

  create_table "spree_state_changes", id: :serial, force: :cascade do |t|
    t.string "name"
    t.string "previous_state"
    t.integer "stateful_id"
    t.integer "user_id"
    t.string "stateful_type"
    t.string "next_state"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["stateful_id", "stateful_type"], name: "index_spree_state_changes_on_stateful_id_and_stateful_type"
  end

  create_table "spree_states", id: :serial, force: :cascade do |t|
    t.string "name"
    t.string "abbr"
    t.integer "country_id"
    t.datetime "updated_at"
    t.index ["country_id"], name: "index_spree_states_on_country_id"
  end

  create_table "spree_stock_items", id: :serial, force: :cascade do |t|
    t.integer "stock_location_id"
    t.integer "variant_id"
    t.integer "count_on_hand", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "backorderable", default: false
    t.datetime "deleted_at"
    t.index ["backorderable"], name: "index_spree_stock_items_on_backorderable"
    t.index ["deleted_at"], name: "index_spree_stock_items_on_deleted_at"
    t.index ["stock_location_id", "variant_id"], name: "stock_item_by_loc_and_var_id"
    t.index ["stock_location_id"], name: "index_spree_stock_items_on_stock_location_id"
    t.index ["variant_id"], name: "index_spree_stock_items_on_variant_id"
  end

  create_table "spree_stock_locations", id: :serial, force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "default", default: false, null: false
    t.string "address1"
    t.string "address2"
    t.string "city"
    t.integer "state_id"
    t.string "state_name"
    t.integer "country_id"
    t.string "zipcode"
    t.string "phone"
    t.boolean "active", default: true
    t.boolean "backorderable_default", default: false
    t.boolean "propagate_all_variants", default: true
    t.string "admin_name"
    t.index ["active"], name: "index_spree_stock_locations_on_active"
    t.index ["backorderable_default"], name: "index_spree_stock_locations_on_backorderable_default"
    t.index ["country_id"], name: "index_spree_stock_locations_on_country_id"
    t.index ["propagate_all_variants"], name: "index_spree_stock_locations_on_propagate_all_variants"
    t.index ["state_id"], name: "index_spree_stock_locations_on_state_id"
  end

  create_table "spree_stock_movements", id: :serial, force: :cascade do |t|
    t.integer "stock_item_id"
    t.integer "quantity", default: 0
    t.string "action"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "originator_type"
    t.integer "originator_id"
    t.index ["originator_id", "originator_type"], name: "index_stock_movements_on_originator_id_and_originator_type"
    t.index ["stock_item_id"], name: "index_spree_stock_movements_on_stock_item_id"
  end

  create_table "spree_stock_transfers", id: :serial, force: :cascade do |t|
    t.string "type"
    t.string "reference"
    t.integer "source_location_id"
    t.integer "destination_location_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "number"
    t.index ["destination_location_id"], name: "index_spree_stock_transfers_on_destination_location_id"
    t.index ["number"], name: "index_spree_stock_transfers_on_number", unique: true
    t.index ["source_location_id"], name: "index_spree_stock_transfers_on_source_location_id"
  end

  create_table "spree_store_credit_categories", id: :serial, force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "spree_store_credit_events", id: :serial, force: :cascade do |t|
    t.integer "store_credit_id", null: false
    t.string "action", null: false
    t.decimal "amount", precision: 8, scale: 2
    t.string "authorization_code", null: false
    t.decimal "user_total_amount", precision: 8, scale: 2, default: "0.0", null: false
    t.integer "originator_id"
    t.string "originator_type"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["originator_id", "originator_type"], name: "spree_store_credit_events_originator"
    t.index ["store_credit_id"], name: "index_spree_store_credit_events_on_store_credit_id"
  end

  create_table "spree_store_credit_types", id: :serial, force: :cascade do |t|
    t.string "name"
    t.integer "priority"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["priority"], name: "index_spree_store_credit_types_on_priority"
  end

  create_table "spree_store_credits", id: :serial, force: :cascade do |t|
    t.integer "user_id"
    t.integer "category_id"
    t.integer "created_by_id"
    t.decimal "amount", precision: 8, scale: 2, default: "0.0", null: false
    t.decimal "amount_used", precision: 8, scale: 2, default: "0.0", null: false
    t.text "memo"
    t.datetime "deleted_at"
    t.string "currency"
    t.decimal "amount_authorized", precision: 8, scale: 2, default: "0.0", null: false
    t.integer "originator_id"
    t.string "originator_type"
    t.integer "type_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_spree_store_credits_on_deleted_at"
    t.index ["originator_id", "originator_type"], name: "spree_store_credits_originator"
    t.index ["type_id"], name: "index_spree_store_credits_on_type_id"
    t.index ["user_id"], name: "index_spree_store_credits_on_user_id"
  end

  create_table "spree_stores", id: :serial, force: :cascade do |t|
    t.string "name"
    t.string "url"
    t.text "meta_description"
    t.text "meta_keywords"
    t.string "seo_title"
    t.string "mail_from_address"
    t.string "default_currency"
    t.string "code"
    t.boolean "default", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "facebook"
    t.string "twitter"
    t.string "instagram"
    t.string "supported_currencies"
    t.string "default_locale"
    t.string "customer_support_email"
    t.integer "default_country_id"
    t.text "description"
    t.text "address"
    t.string "contact_phone"
    t.string "new_order_notifications_email"
    t.integer "checkout_zone_id"
    t.string "seo_robots"
    t.string "supported_locales"
    t.index "lower((code)::text)", name: "index_spree_stores_on_lower_code", unique: true
    t.index ["default"], name: "index_spree_stores_on_default"
    t.index ["url"], name: "index_spree_stores_on_url"
  end

  create_table "spree_taggings", id: :serial, force: :cascade do |t|
    t.integer "tag_id"
    t.string "taggable_type"
    t.integer "taggable_id"
    t.string "tagger_type"
    t.integer "tagger_id"
    t.string "context", limit: 128
    t.datetime "created_at"
    t.index ["context"], name: "index_spree_taggings_on_context"
    t.index ["tag_id", "taggable_id", "taggable_type", "context", "tagger_id", "tagger_type"], name: "spree_taggings_idx", unique: true
    t.index ["tag_id"], name: "index_spree_taggings_on_tag_id"
    t.index ["taggable_id", "taggable_type", "tagger_id", "context"], name: "spree_taggings_idy"
    t.index ["taggable_id"], name: "index_spree_taggings_on_taggable_id"
    t.index ["taggable_type"], name: "index_spree_taggings_on_taggable_type"
    t.index ["tagger_id", "tagger_type"], name: "index_spree_taggings_on_tagger_id_and_tagger_type"
    t.index ["tagger_id"], name: "index_spree_taggings_on_tagger_id"
  end

  create_table "spree_tags", id: :serial, force: :cascade do |t|
    t.string "name"
    t.integer "taggings_count", default: 0
    t.index ["name"], name: "index_spree_tags_on_name", unique: true
  end

  create_table "spree_tax_categories", id: :serial, force: :cascade do |t|
    t.string "name"
    t.string "description"
    t.boolean "is_default", default: false
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "tax_code"
    t.index ["deleted_at"], name: "index_spree_tax_categories_on_deleted_at"
    t.index ["is_default"], name: "index_spree_tax_categories_on_is_default"
  end

  create_table "spree_tax_rates", id: :serial, force: :cascade do |t|
    t.decimal "amount", precision: 8, scale: 5
    t.integer "zone_id"
    t.integer "tax_category_id"
    t.boolean "included_in_price", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name"
    t.boolean "show_rate_in_label", default: true
    t.datetime "deleted_at"
    t.index ["deleted_at"], name: "index_spree_tax_rates_on_deleted_at"
    t.index ["included_in_price"], name: "index_spree_tax_rates_on_included_in_price"
    t.index ["show_rate_in_label"], name: "index_spree_tax_rates_on_show_rate_in_label"
    t.index ["tax_category_id"], name: "index_spree_tax_rates_on_tax_category_id"
    t.index ["zone_id"], name: "index_spree_tax_rates_on_zone_id"
  end

  create_table "spree_taxonomies", id: :serial, force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "position", default: 0
    t.index ["position"], name: "index_spree_taxonomies_on_position"
  end

  create_table "spree_taxons", id: :serial, force: :cascade do |t|
    t.integer "parent_id"
    t.integer "position", default: 0
    t.string "name", null: false
    t.string "permalink"
    t.integer "taxonomy_id"
    t.integer "lft"
    t.integer "rgt"
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "meta_title"
    t.string "meta_description"
    t.string "meta_keywords"
    t.integer "depth"
    t.boolean "hide_from_nav", default: false
    t.index ["lft"], name: "index_spree_taxons_on_lft"
    t.index ["name"], name: "index_spree_taxons_on_name"
    t.index ["parent_id"], name: "index_taxons_on_parent_id"
    t.index ["permalink"], name: "index_taxons_on_permalink"
    t.index ["position"], name: "index_spree_taxons_on_position"
    t.index ["rgt"], name: "index_spree_taxons_on_rgt"
    t.index ["taxonomy_id"], name: "index_taxons_on_taxonomy_id"
  end

  create_table "spree_trackers", id: :serial, force: :cascade do |t|
    t.string "environment"
    t.string "analytics_id"
    t.boolean "active", default: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "engine", default: 0, null: false
    t.index ["active"], name: "index_spree_trackers_on_active"
  end

  create_table "spree_user_blocks", force: :cascade do |t|
    t.integer "blocker_id", null: false
    t.integer "blocked_id", null: false
    t.datetime "created_at", null: false
    t.index ["blocked_id"], name: "index_spree_user_blocks_on_blocked_id"
    t.index ["blocker_id", "blocked_id"], name: "index_spree_user_blocks_on_blocker_id_and_blocked_id", unique: true
  end

  create_table "spree_user_profiles", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "handle"
    t.string "name", limit: 40
    t.text "bio"
    t.string "website", limit: 200
    t.jsonb "links", default: {}, null: false
    t.string "visibility", default: "public", null: false
    t.datetime "handle_changed_at"
    t.datetime "hidden_at"
    t.string "hidden_reason"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index "lower((handle)::text)", name: "index_spree_user_profiles_on_lower_handle", unique: true
    t.index ["user_id"], name: "index_spree_user_profiles_on_user_id", unique: true
  end

  create_table "spree_user_tracks", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "source", default: "ai", null: false
    t.string "status", default: "queued", null: false
    t.string "title"
    t.jsonb "request", default: {}, null: false
    t.jsonb "generation", default: {}, null: false
    t.jsonb "profile"
    t.jsonb "loop_info"
    t.text "error"
    t.string "webhook_secret", null: false
    t.datetime "submitted_at"
    t.datetime "checked_at"
    t.datetime "ready_at"
    t.datetime "credit_refunded_at"
    t.datetime "deleted_at"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["created_at"], name: "index_spree_user_tracks_on_created_at"
    t.index ["status", "submitted_at"], name: "index_spree_user_tracks_on_status_and_submitted_at"
    t.index ["user_id", "created_at"], name: "index_spree_user_tracks_on_user_id_and_created_at"
  end

  create_table "spree_users", id: :serial, force: :cascade do |t|
    t.string "encrypted_password", limit: 128
    t.string "password_salt", limit: 128
    t.string "email"
    t.string "remember_token"
    t.string "persistence_token"
    t.string "reset_password_token"
    t.string "perishable_token"
    t.integer "sign_in_count", default: 0, null: false
    t.integer "failed_attempts", default: 0, null: false
    t.datetime "last_request_at"
    t.datetime "current_sign_in_at"
    t.datetime "last_sign_in_at"
    t.string "current_sign_in_ip"
    t.string "last_sign_in_ip"
    t.string "login"
    t.integer "ship_address_id"
    t.integer "bill_address_id"
    t.string "authentication_token"
    t.string "unlock_token"
    t.datetime "locked_at"
    t.datetime "reset_password_sent_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "spree_api_key", limit: 48
    t.datetime "remember_created_at"
    t.datetime "deleted_at"
    t.string "confirmation_token"
    t.datetime "confirmed_at"
    t.datetime "confirmation_sent_at"
    t.decimal "referral_credits"
    t.boolean "referrer_benefit_enabled", default: true
    t.integer "loyalty_points_balance", default: 0, null: false
    t.integer "lock_version", default: 0, null: false
    t.index ["bill_address_id"], name: "index_spree_users_on_bill_address_id"
    t.index ["deleted_at"], name: "index_spree_users_on_deleted_at"
    t.index ["email"], name: "email_idx_unique", unique: true
    t.index ["ship_address_id"], name: "index_spree_users_on_ship_address_id"
    t.index ["spree_api_key"], name: "index_spree_users_on_spree_api_key"
  end

  create_table "spree_variants", id: :serial, force: :cascade do |t|
    t.string "sku", default: "", null: false
    t.decimal "weight", precision: 8, scale: 2, default: "0.0"
    t.decimal "height", precision: 8, scale: 2
    t.decimal "width", precision: 8, scale: 2
    t.decimal "depth", precision: 8, scale: 2
    t.datetime "deleted_at"
    t.boolean "is_master", default: false
    t.integer "product_id"
    t.decimal "cost_price", precision: 10, scale: 2
    t.integer "position"
    t.string "cost_currency"
    t.boolean "track_inventory", default: true
    t.integer "tax_category_id"
    t.datetime "updated_at", null: false
    t.datetime "discontinue_on"
    t.datetime "created_at", null: false
    t.index ["deleted_at"], name: "index_spree_variants_on_deleted_at"
    t.index ["discontinue_on"], name: "index_spree_variants_on_discontinue_on"
    t.index ["is_master"], name: "index_spree_variants_on_is_master"
    t.index ["position"], name: "index_spree_variants_on_position"
    t.index ["product_id"], name: "index_spree_variants_on_product_id"
    t.index ["sku"], name: "index_spree_variants_on_sku"
    t.index ["tax_category_id"], name: "index_spree_variants_on_tax_category_id"
    t.index ["track_inventory"], name: "index_spree_variants_on_track_inventory"
  end

  create_table "spree_zone_members", id: :serial, force: :cascade do |t|
    t.string "zoneable_type"
    t.integer "zoneable_id"
    t.integer "zone_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["zone_id"], name: "index_spree_zone_members_on_zone_id"
    t.index ["zoneable_id", "zoneable_type"], name: "index_spree_zone_members_on_zoneable_id_and_zoneable_type"
  end

  create_table "spree_zones", id: :serial, force: :cascade do |t|
    t.string "name"
    t.string "description"
    t.boolean "default_tax", default: false
    t.integer "zone_members_count", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "kind", default: "state"
    t.index ["default_tax"], name: "index_spree_zones_on_default_tax"
    t.index ["kind"], name: "index_spree_zones_on_kind"
  end

  create_table "thread_tables", force: :cascade do |t|
    t.boolean "archived"
    t.boolean "stale"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.bigint "contact_id"
    t.string "status", default: "open", null: false
    t.string "channel"
    t.string "subject"
    t.bigint "assignee_id"
    t.datetime "snoozed_until"
    t.datetime "last_message_at"
    t.integer "staff_unread_count", default: 0, null: false
    t.integer "customer_unread_count", default: 0, null: false
    t.bigint "visitor_session_id"
    t.index ["assignee_id"], name: "index_thread_tables_on_assignee_id"
    t.index ["contact_id"], name: "index_thread_tables_on_contact_id"
    t.index ["status", "last_message_at"], name: "index_thread_tables_on_status_and_last_message_at"
    t.index ["updated_at"], name: "index_thread_tables_on_updated_at"
    t.index ["visitor_session_id"], name: "index_thread_tables_on_visitor_session_id"
  end

  create_table "user_follows", force: :cascade do |t|
    t.integer "follower_id"
    t.integer "following_id"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
  end

  create_table "visitor_page_views", force: :cascade do |t|
    t.bigint "visitor_session_id", null: false
    t.text "url", null: false
    t.string "title"
    t.datetime "created_at", null: false
    t.index ["created_at"], name: "index_visitor_page_views_on_created_at"
    t.index ["visitor_session_id", "created_at"], name: "index_visitor_page_views_on_visitor_session_id_and_created_at"
  end

  create_table "visitor_sessions", force: :cascade do |t|
    t.bigint "contact_id", null: false
    t.string "token", null: false
    t.datetime "started_at", null: false
    t.datetime "last_seen_at", null: false
    t.text "current_url"
    t.string "current_title"
    t.text "referrer"
    t.string "utm_source"
    t.string "utm_medium"
    t.string "utm_campaign"
    t.text "user_agent"
    t.string "device"
    t.string "ip"
    t.string "country"
    t.bigint "order_id"
    t.integer "page_views", default: 0, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.string "surface"
    t.string "platform"
    t.string "app_version"
    t.bigint "user_id"
    t.index ["contact_id", "last_seen_at"], name: "index_visitor_sessions_on_contact_id_and_last_seen_at"
    t.index ["contact_id", "surface", "last_seen_at"], name: "index_visitor_sessions_on_contact_surface_last_seen"
    t.index ["last_seen_at"], name: "index_visitor_sessions_on_last_seen_at"
    t.index ["order_id"], name: "index_visitor_sessions_on_order_id"
    t.index ["surface", "last_seen_at"], name: "index_visitor_sessions_on_surface_and_last_seen_at"
    t.index ["token"], name: "index_visitor_sessions_on_token", unique: true
    t.index ["user_id", "last_seen_at"], name: "index_visitor_sessions_on_user_id_and_last_seen_at"
  end

  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "affiliate_clicks", "affiliate_accounts", on_delete: :cascade
  add_foreign_key "affiliate_commissions", "affiliate_accounts"
  add_foreign_key "affiliate_commissions", "affiliate_payouts"
  add_foreign_key "affiliate_commissions", "spree_orders", column: "order_id"
  add_foreign_key "affiliate_payouts", "affiliate_accounts"
  add_foreign_key "app_feedbacks", "spree_users", column: "user_id", on_delete: :nullify
  add_foreign_key "contacts", "spree_users", column: "user_id", on_delete: :nullify
  add_foreign_key "favorites", "spree_users", column: "user_id"
  add_foreign_key "favorites", "spree_variants", column: "variant_id"
  add_foreign_key "live_stream_contacts", "contacts"
  add_foreign_key "live_stream_contacts", "live_streams"
  add_foreign_key "live_streams", "spree_users", column: "actor_id"
  add_foreign_key "live_streams", "thread_tables"
  add_foreign_key "messages", "spree_users", column: "author_id", on_delete: :nullify
  add_foreign_key "messages", "thread_tables"
  add_foreign_key "push_notifications", "spree_users", column: "sent_by_id"
  add_foreign_key "push_subscriptions", "spree_users", column: "user_id"
  add_foreign_key "spree_content_reports", "spree_users", column: "reporter_id", on_delete: :nullify
  add_foreign_key "spree_content_reports", "spree_users", column: "resolved_by_id", on_delete: :nullify
  add_foreign_key "spree_creator_accounts", "spree_users", column: "user_id"
  add_foreign_key "spree_creator_applications", "spree_users", column: "user_id"
  add_foreign_key "spree_creator_earnings", "spree_creator_accounts", column: "creator_account_id"
  add_foreign_key "spree_creator_earnings", "spree_creator_payouts", column: "creator_payout_id"
  add_foreign_key "spree_creator_payouts", "spree_creator_accounts", column: "creator_account_id"
  add_foreign_key "spree_digital_assets", "spree_variants", column: "variant_id"
  add_foreign_key "spree_digital_ownerships", "spree_users", column: "user_id"
  add_foreign_key "spree_digital_ownerships", "spree_variants", column: "variant_id"
  add_foreign_key "spree_oauth_access_grants", "spree_oauth_applications", column: "application_id"
  add_foreign_key "spree_oauth_access_tokens", "spree_oauth_applications", column: "application_id"
  add_foreign_key "spree_orders", "affiliate_accounts", on_delete: :nullify
  add_foreign_key "spree_product_answers", "spree_product_questions", column: "question_id", on_delete: :cascade
  add_foreign_key "spree_product_answers", "spree_users", column: "user_id", on_delete: :nullify
  add_foreign_key "spree_product_questions", "spree_products", column: "product_id", on_delete: :cascade
  add_foreign_key "spree_product_questions", "spree_users", column: "user_id", on_delete: :nullify
  add_foreign_key "spree_product_videos", "spree_products", column: "product_id"
  add_foreign_key "spree_products", "spree_users", column: "creator_id"
  add_foreign_key "spree_review_attributes_taxons", "spree_review_attributes", column: "review_attribute_id", on_delete: :cascade
  add_foreign_key "spree_review_attributes_taxons", "spree_taxons", column: "taxon_id", on_delete: :cascade
  add_foreign_key "spree_review_point_awards", "spree_products", column: "product_id", on_delete: :cascade
  add_foreign_key "spree_review_point_awards", "spree_reviews", column: "review_id", on_delete: :nullify
  add_foreign_key "spree_review_point_awards", "spree_users", column: "user_id", on_delete: :cascade
  add_foreign_key "spree_review_requests", "spree_orders", column: "order_id"
  add_foreign_key "spree_review_requests", "spree_users", column: "user_id", on_delete: :nullify
  add_foreign_key "spree_review_votes", "spree_reviews", column: "review_id", on_delete: :cascade
  add_foreign_key "spree_review_votes", "spree_users", column: "user_id", on_delete: :cascade
  add_foreign_key "spree_reviews", "spree_line_items", column: "line_item_id", on_delete: :nullify
  add_foreign_key "spree_reviews", "spree_orders", column: "order_id", on_delete: :nullify
  add_foreign_key "spree_reviews", "spree_review_requests", column: "review_request_id", on_delete: :nullify
  add_foreign_key "spree_reviews", "spree_users", column: "moderated_by_id", on_delete: :nullify
  add_foreign_key "spree_reviews", "spree_users", column: "reply_author_id", on_delete: :nullify
  add_foreign_key "spree_reviews", "spree_users", column: "user_id", on_delete: :nullify
  add_foreign_key "spree_reviews", "spree_variants", column: "variant_id", on_delete: :nullify
  add_foreign_key "spree_user_blocks", "spree_users", column: "blocked_id"
  add_foreign_key "spree_user_blocks", "spree_users", column: "blocker_id"
  add_foreign_key "spree_user_profiles", "spree_users", column: "user_id"
  add_foreign_key "spree_user_tracks", "spree_users", column: "user_id", on_delete: :cascade
  add_foreign_key "thread_tables", "contacts", on_delete: :nullify
  add_foreign_key "thread_tables", "spree_users", column: "assignee_id", on_delete: :nullify
  add_foreign_key "thread_tables", "visitor_sessions", on_delete: :nullify
  add_foreign_key "visitor_page_views", "visitor_sessions", on_delete: :cascade
  add_foreign_key "visitor_sessions", "contacts", on_delete: :cascade
  add_foreign_key "visitor_sessions", "spree_orders", column: "order_id", on_delete: :nullify
  add_foreign_key "visitor_sessions", "spree_users", column: "user_id", on_delete: :nullify
end
