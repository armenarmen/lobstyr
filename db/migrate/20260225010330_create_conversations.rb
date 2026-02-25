class CreateConversations < ActiveRecord::Migration[8.1]
  def change
    create_table :conversations do |t|
      t.references :agent, null: false, foreign_key: true
      t.string :session_key
      t.string :channel_type
      t.string :channel_identifier
      t.string :title
      t.text :summary
      t.datetime :last_activity_at

      t.timestamps
    end

    add_index :conversations, :session_key, unique: true
  end
end
