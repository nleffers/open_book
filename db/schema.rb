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

ActiveRecord::Schema[8.1].define(version: 2026_12_27_030508) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "access_requests", force: :cascade do |t|
    t.bigint "user_id"
    t.bigint "support_user_id"
    t.datetime "allowed_at"
    t.datetime "dismissed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["support_user_id"], name: "index_access_requests_on_support_user_id"
    t.index ["user_id"], name: "index_access_requests_on_user_id"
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

  create_table "bans", force: :cascade do |t|
    t.bigint "readership_id"
    t.bigint "reported_comment_id"
    t.string "email_address_digest"
    t.text "reason", null: false
    t.text "appeal"
    t.datetime "appealed_at"
    t.datetime "appeal_emailed_at"
    t.datetime "turned_down_at"
    t.datetime "lifted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["readership_id"], name: "index_bans_on_readership_id"
    t.index ["readership_id"], name: "index_current_bans_by_moderators", unique: true, where: "((lifted_at IS NULL) AND (reported_comment_id IS NOT NULL))"
    t.index ["readership_id"], name: "index_current_bans_by_writers", unique: true, where: "((lifted_at IS NULL) AND (reported_comment_id IS NULL))"
    t.index ["reported_comment_id"], name: "index_bans_on_reported_comment_id"
    t.index ["user_id"], name: "index_bans_on_user_id", unique: true, where: "(lifted_at IS NULL)"
  end

  create_table "chapter_reads", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "chapter_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["chapter_id"], name: "index_chapter_reads_on_chapter_id"
    t.index ["user_id", "chapter_id"], name: "index_chapter_reads_on_user_id_and_chapter_id", unique: true
  end

  create_table "chapters", force: :cascade do |t|
    t.bigint "draft_id", null: false
    t.integer "position", null: false
    t.string "title"
    t.text "body_html", null: false
    t.boolean "viewable", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["draft_id", "position"], name: "index_chapters_on_draft_id_and_position", unique: true
  end

  create_table "comments", force: :cascade do |t|
    t.bigint "chapter_id", null: false
    t.bigint "readership_id"
    t.text "body", null: false
    t.integer "start_offset", null: false
    t.integer "end_offset", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at"
    t.datetime "read_at"
    t.boolean "deleted_by_moderator", default: false, null: false
    t.index ["chapter_id"], name: "index_comments_on_chapter_id"
    t.index ["readership_id"], name: "index_comments_on_readership_id"
  end

  create_table "drafts", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.integer "number", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "notes"
    t.string "unit", default: "chapter", null: false
    t.index ["project_id", "number"], name: "index_drafts_on_project_id_and_number", unique: true
  end

  create_table "identity_checks", force: :cascade do |t|
    t.bigint "reported_comment_id", null: false
    t.bigint "moderator_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["moderator_id"], name: "index_identity_checks_on_moderator_id"
    t.index ["reported_comment_id"], name: "index_identity_checks_on_reported_comment_id"
  end

  create_table "invitations", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "email_address", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id", "email_address"], name: "index_invitations_on_project_id_and_email_address", unique: true
  end

  create_table "notifications", force: :cascade do |t|
    t.bigint "readership_id", null: false
    t.bigint "draft_id", null: false
    t.boolean "new_draft", default: false, null: false
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["draft_id"], name: "index_notifications_on_draft_id"
    t.index ["readership_id"], name: "index_notifications_on_readership_id"
  end

  create_table "postings", force: :cascade do |t|
    t.bigint "chapter_id", null: false
    t.string "title"
    t.boolean "show_pen_name", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["chapter_id"], name: "index_postings_on_chapter_id", unique: true
    t.index ["created_at"], name: "index_postings_on_created_at"
  end

  create_table "projects", force: :cascade do |t|
    t.bigint "writer_id", null: false
    t.string "title", null: false
    t.text "description"
    t.bigint "series_id"
    t.integer "series_position"
    t.integer "last_draft_number", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["series_id", "series_position"], name: "index_projects_on_series_id_and_series_position", unique: true
    t.index ["writer_id"], name: "index_projects_on_writer_id"
  end

  create_table "readerships", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "user_id"
    t.string "pseudonym", null: false
    t.datetime "removed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "emails", default: true, null: false
    t.boolean "open_mic", default: false, null: false
    t.index ["project_id", "pseudonym"], name: "index_readerships_on_project_id_and_pseudonym", unique: true
    t.index ["project_id", "user_id"], name: "index_current_readerships_on_project_id_and_user_id", unique: true, where: "(removed_at IS NULL)"
    t.index ["user_id"], name: "index_readerships_on_user_id"
  end

  create_table "reported_comments", force: :cascade do |t|
    t.bigint "comment_id"
    t.bigint "project_id"
    t.bigint "commenter_id"
    t.string "pseudonym"
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["comment_id"], name: "index_reported_comments_on_comment_id", unique: true
    t.index ["commenter_id"], name: "index_reported_comments_on_commenter_id"
    t.index ["project_id"], name: "index_reported_comments_on_project_id"
  end

  create_table "reports", force: :cascade do |t|
    t.bigint "reported_comment_id", null: false
    t.bigint "reporter_id"
    t.text "body", null: false
    t.text "note"
    t.datetime "emailed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["reported_comment_id"], name: "index_reports_on_reported_comment_id"
    t.index ["reporter_id"], name: "index_reports_on_reporter_id"
  end

  create_table "series", force: :cascade do |t|
    t.bigint "writer_id", null: false
    t.string "title", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["writer_id"], name: "index_series_on_writer_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "second_step_at"
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "tickets", force: :cascade do |t|
    t.bigint "user_id"
    t.string "email_address"
    t.text "body", null: false
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_tickets_on_user_id"
  end

  create_table "uploads", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "status", default: "waiting", null: false
    t.string "file_type", null: false
    t.text "html"
    t.string "failure"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id"], name: "index_uploads_on_project_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "adult_confirmed_at", null: false
    t.string "name", null: false
    t.string "pen_name"
    t.boolean "support", default: false, null: false
    t.boolean "demo", default: false, null: false
    t.boolean "email_notifications", default: true, null: false
    t.boolean "in_app_notifications", default: true, null: false
    t.string "unconfirmed_email_address"
    t.string "color_scheme", default: "light dark", null: false
    t.string "text_size", default: "normal", null: false
    t.boolean "moderator", default: false, null: false
    t.datetime "email_address_confirmed_at"
    t.string "otp_secret"
    t.datetime "otp_used_at"
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  create_table "votes", force: :cascade do |t|
    t.bigint "comment_id", null: false
    t.bigint "readership_id", null: false
    t.boolean "agree", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["comment_id", "readership_id"], name: "index_votes_on_comment_id_and_readership_id", unique: true
    t.index ["readership_id"], name: "index_votes_on_readership_id"
  end

  add_foreign_key "access_requests", "users"
  add_foreign_key "access_requests", "users", column: "support_user_id"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "bans", "readerships"
  add_foreign_key "bans", "reported_comments"
  add_foreign_key "bans", "users"
  add_foreign_key "chapter_reads", "chapters"
  add_foreign_key "chapter_reads", "users"
  add_foreign_key "chapters", "drafts"
  add_foreign_key "comments", "chapters"
  add_foreign_key "comments", "readerships"
  add_foreign_key "drafts", "projects"
  add_foreign_key "identity_checks", "reported_comments"
  add_foreign_key "identity_checks", "users", column: "moderator_id"
  add_foreign_key "invitations", "projects"
  add_foreign_key "notifications", "drafts"
  add_foreign_key "notifications", "readerships"
  add_foreign_key "postings", "chapters"
  add_foreign_key "projects", "series"
  add_foreign_key "projects", "users", column: "writer_id"
  add_foreign_key "readerships", "projects"
  add_foreign_key "readerships", "users"
  add_foreign_key "reported_comments", "comments"
  add_foreign_key "reported_comments", "projects"
  add_foreign_key "reported_comments", "users", column: "commenter_id"
  add_foreign_key "reports", "reported_comments"
  add_foreign_key "reports", "users", column: "reporter_id"
  add_foreign_key "series", "users", column: "writer_id"
  add_foreign_key "sessions", "users"
  add_foreign_key "tickets", "users"
  add_foreign_key "uploads", "projects"
  add_foreign_key "votes", "comments"
  add_foreign_key "votes", "readerships"
end
