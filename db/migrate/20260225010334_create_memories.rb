class CreateMemories < ActiveRecord::Migration[8.1]
  def change
    create_table :memories do |t|
      t.references :agent, null: false, foreign_key: true
      t.string :category
      t.string :key
      t.text :content, null: false
      t.datetime :last_accessed_at

      t.timestamps
    end

    add_index :memories, [ :agent_id, :key ], unique: true, where: "key IS NOT NULL"
  end
end
