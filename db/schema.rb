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

ActiveRecord::Schema[8.1].define(version: 2026_12_08_220000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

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
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "buddy_requests", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.bigint "sender_id", null: false
    t.bigint "receiver_id", null: false
    t.integer "status", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "event_id, LEAST(sender_id, receiver_id), GREATEST(sender_id, receiver_id)", name: "index_buddy_requests_on_event_and_pair", unique: true
    t.index ["receiver_id"], name: "index_buddy_requests_on_receiver_id"
    t.index ["sender_id"], name: "index_buddy_requests_on_sender_id"
  end

  create_table "checkout_sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "stripe_checkout_session_id", null: false
    t.string "url", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["stripe_checkout_session_id"], name: "index_checkout_sessions_on_stripe_checkout_session_id", unique: true
    t.index ["user_id"], name: "index_checkout_sessions_on_user_id", unique: true
  end

  create_table "communities", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "school_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["school_id"], name: "index_communities_on_school_id"
  end

  create_table "community_memberships", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "community_id", null: false
    t.string "status", default: "active", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["community_id"], name: "index_community_memberships_on_community_id"
    t.index ["user_id", "community_id"], name: "index_community_memberships_on_user_id_and_community_id", unique: true
  end

  create_table "event_posts", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.bigint "user_id", null: false
    t.text "body"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "activity_kind", default: "comment", null: false
    t.index ["event_id"], name: "index_event_posts_on_event_id"
    t.index ["user_id"], name: "index_event_posts_on_user_id"
  end

  create_table "event_rsvps", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.bigint "user_id", null: false
    t.integer "status"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "admission_state"
    t.datetime "confirmed_at"
    t.boolean "open_to_buddies", default: false, null: false
    t.datetime "checked_in_at"
    t.index ["event_id", "user_id"], name: "index_event_rsvps_on_event_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_event_rsvps_on_user_id"
  end

  create_table "events", force: :cascade do |t|
    t.string "title"
    t.bigint "user_id", null: false
    t.datetime "starts_at"
    t.string "location"
    t.integer "visibility"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "featured", default: false, null: false
    t.bigint "community_id"
    t.integer "capacity"
    t.datetime "ends_at"
    t.integer "status", default: 0, null: false
    t.text "description"
    t.boolean "online", default: false, null: false
    t.decimal "latitude", precision: 10, scale: 6
    t.decimal "longitude", precision: 10, scale: 6
    t.datetime "canceled_at"
    t.boolean "approval_required", default: false, null: false
    t.string "category"
    t.index ["community_id"], name: "index_events_on_community_id"
    t.index ["user_id"], name: "index_events_on_user_id"
  end

  create_table "interests", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_interests_on_lower_name", unique: true
  end

  create_table "notification_deliveries", force: :cascade do |t|
    t.bigint "notification_id", null: false
    t.string "channel", null: false
    t.string "status", default: "queued", null: false
    t.string "provider_id"
    t.boolean "retryable", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "sms_retry_count", default: 0, null: false
    t.datetime "retry_at"
    t.index ["notification_id", "channel"], name: "index_notification_deliveries_on_notification_id_and_channel", unique: true
    t.index ["provider_id"], name: "index_notification_deliveries_on_provider_id", unique: true, where: "(provider_id IS NOT NULL)"
  end

  create_table "notification_preferences", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.jsonb "channels", default: ["in_app"], null: false
    t.boolean "reminders_enabled", default: true, null: false
    t.boolean "sms_consent", default: false, null: false
    t.string "email_address"
    t.string "phone_number"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_notification_preferences_on_user_id", unique: true
  end

  create_table "notifications", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "event_id"
    t.string "notification_type", null: false
    t.text "body", null: false
    t.string "source_key"
    t.datetime "scheduled_start"
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id"], name: "index_notifications_on_event_id"
    t.index ["user_id", "event_id", "notification_type", "source_key"], name: "index_notifications_on_recipient_and_trigger", unique: true
    t.index ["user_id"], name: "index_notifications_on_user_id"
  end

  create_table "plans", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "max_active_events", default: 2, null: false
    t.boolean "featured_events", default: false, null: false
    t.index ["name"], name: "index_plans_on_name", unique: true
  end

  create_table "saved_events", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "event_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id"], name: "index_saved_events_on_event_id"
    t.index ["user_id", "event_id"], name: "index_saved_events_on_user_id_and_event_id", unique: true
  end

  create_table "school_verification_requests", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "email", null: false
    t.datetime "expires_at", null: false
    t.datetime "used_at"
    t.datetime "replaced_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "created_at"], name: "index_school_verification_requests_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_school_verification_requests_on_pending_user", unique: true, where: "((used_at IS NULL) AND (replaced_at IS NULL))"
  end

  create_table "schools", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_schools_on_name", unique: true
  end

  create_table "stripe_events", force: :cascade do |t|
    t.string "stripe_event_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["stripe_event_id"], name: "index_stripe_events_on_stripe_event_id", unique: true
  end

  create_table "subscriptions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "stripe_customer_id"
    t.string "stripe_subscription_id", null: false
    t.string "status", default: "active", null: false
    t.boolean "cancel_at_period_end", default: false, null: false
    t.datetime "current_period_end"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["stripe_subscription_id"], name: "index_subscriptions_on_stripe_subscription_id", unique: true
    t.index ["user_id"], name: "index_subscriptions_on_user_id", unique: true
  end

  create_table "user_interests", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "interest_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["interest_id"], name: "index_user_interests_on_interest_id"
    t.index ["user_id", "interest_id"], name: "index_user_interests_on_user_id_and_interest_id", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "name"
    t.string "email"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "encrypted_password", default: "", null: false
    t.bigint "verified_school_id"
    t.datetime "school_verified_at"
    t.string "verified_school_email"
    t.string "phone_number"
    t.integer "role", default: 0, null: false
    t.bigint "plan_id"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["plan_id"], name: "index_users_on_plan_id"
    t.index ["verified_school_id"], name: "index_users_on_verified_school_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "buddy_requests", "events"
  add_foreign_key "buddy_requests", "users", column: "receiver_id"
  add_foreign_key "buddy_requests", "users", column: "sender_id"
  add_foreign_key "checkout_sessions", "users"
  add_foreign_key "communities", "schools"
  add_foreign_key "community_memberships", "communities"
  add_foreign_key "community_memberships", "users"
  add_foreign_key "event_posts", "events"
  add_foreign_key "event_posts", "users"
  add_foreign_key "event_rsvps", "events"
  add_foreign_key "event_rsvps", "users"
  add_foreign_key "events", "communities"
  add_foreign_key "events", "users"
  add_foreign_key "notification_deliveries", "notifications"
  add_foreign_key "notification_preferences", "users"
  add_foreign_key "notifications", "events", on_delete: :nullify
  add_foreign_key "notifications", "users"
  add_foreign_key "saved_events", "events"
  add_foreign_key "saved_events", "users"
  add_foreign_key "school_verification_requests", "users"
  add_foreign_key "subscriptions", "users"
  add_foreign_key "user_interests", "interests"
  add_foreign_key "user_interests", "users"
  add_foreign_key "users", "plans"
  add_foreign_key "users", "schools", column: "verified_school_id"
end
