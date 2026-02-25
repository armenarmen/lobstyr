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

ActiveRecord::Schema[8.1].define(version: 2026_02_25_010335) do
  create_table "agents", force: :cascade do |t|
    t.integer "autonomy_level", default: 0, null: false
    t.datetime "created_at", null: false
    t.boolean "heartbeat_enabled", default: false
    t.text "heartbeat_instructions"
    t.integer "heartbeat_interval_minutes", default: 30
    t.string "heartbeat_model"
    t.json "model_config"
    t.string "name", null: false
    t.string "primary_model"
    t.text "soul"
    t.datetime "updated_at", null: false
  end

  create_table "channels", force: :cascade do |t|
    t.integer "agent_id", null: false
    t.json "config"
    t.datetime "created_at", null: false
    t.string "platform", null: false
    t.string "status", default: "active"
    t.datetime "updated_at", null: false
    t.index ["agent_id"], name: "index_channels_on_agent_id"
  end

  create_table "conversations", force: :cascade do |t|
    t.integer "agent_id", null: false
    t.string "channel_identifier"
    t.string "channel_type"
    t.datetime "created_at", null: false
    t.datetime "last_activity_at"
    t.string "session_key"
    t.text "summary"
    t.string "title"
    t.datetime "updated_at", null: false
    t.index ["agent_id"], name: "index_conversations_on_agent_id"
    t.index ["session_key"], name: "index_conversations_on_session_key", unique: true
  end

  create_table "memories", force: :cascade do |t|
    t.integer "agent_id", null: false
    t.string "category"
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.string "key"
    t.datetime "last_accessed_at"
    t.datetime "updated_at", null: false
    t.index ["agent_id", "key"], name: "index_memories_on_agent_id_and_key", unique: true, where: "key IS NOT NULL"
    t.index ["agent_id"], name: "index_memories_on_agent_id"
  end

  create_table "messages", force: :cascade do |t|
    t.text "content"
    t.integer "conversation_id", null: false
    t.datetime "created_at", null: false
    t.json "metadata"
    t.string "role", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id", "created_at"], name: "index_messages_on_conversation_id_and_created_at"
    t.index ["conversation_id"], name: "index_messages_on_conversation_id"
  end

  create_table "skills", force: :cascade do |t|
    t.integer "agent_id"
    t.datetime "created_at", null: false
    t.boolean "enabled", default: true
    t.text "instructions"
    t.json "metadata"
    t.string "name", null: false
    t.string "slug", null: false
    t.string "source"
    t.datetime "updated_at", null: false
    t.index ["agent_id"], name: "index_skills_on_agent_id"
    t.index ["slug"], name: "index_skills_on_slug", unique: true
  end

  create_table "tool_approvals", force: :cascade do |t|
    t.integer "agent_id", null: false
    t.datetime "created_at", null: false
    t.string "decision", null: false
    t.string "pattern"
    t.string "reason"
    t.string "tool_name", null: false
    t.datetime "updated_at", null: false
    t.index ["agent_id", "tool_name"], name: "index_tool_approvals_on_agent_id_and_tool_name"
    t.index ["agent_id"], name: "index_tool_approvals_on_agent_id"
  end

  add_foreign_key "channels", "agents"
  add_foreign_key "conversations", "agents"
  add_foreign_key "memories", "agents"
  add_foreign_key "messages", "conversations"
  add_foreign_key "skills", "agents"
  add_foreign_key "tool_approvals", "agents"
end
