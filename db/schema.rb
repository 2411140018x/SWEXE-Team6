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

ActiveRecord::Schema[8.1].define(version: 2026_12_11_030000) do
  create_table "areas", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "care_logs", force: :cascade do |t|
    t.integer "cat_id", null: false
    t.integer "user_id"
    t.string "kind", null: false
    t.date "done_on", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cat_id"], name: "index_care_logs_on_cat_id"
    t.index ["user_id"], name: "index_care_logs_on_user_id"
  end

  create_table "cats", force: :cascade do |t|
    t.integer "area_id", null: false
    t.string "name"
    t.string "features"
    t.string "sex"
    t.boolean "ear_cut", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id"
    t.index ["area_id"], name: "index_cats_on_area_id"
    t.index ["user_id"], name: "index_cats_on_user_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "sightings", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "area_id", null: false
    t.integer "cat_id"
    t.string "kind"
    t.text "description"
    t.string "status", default: "未確認", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["area_id"], name: "index_sightings_on_area_id"
    t.index ["cat_id"], name: "index_sightings_on_cat_id"
    t.index ["user_id"], name: "index_sightings_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "role", default: "住民", null: false
    t.integer "area_id"
    t.index ["area_id"], name: "index_users_on_area_id"
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "care_logs", "cats"
  add_foreign_key "care_logs", "users"
  add_foreign_key "cats", "areas"
  add_foreign_key "cats", "users"
  add_foreign_key "sessions", "users"
  add_foreign_key "sightings", "areas"
  add_foreign_key "sightings", "cats"
  add_foreign_key "sightings", "users"
  add_foreign_key "users", "areas"
end
