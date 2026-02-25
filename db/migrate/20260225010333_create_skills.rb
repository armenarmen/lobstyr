class CreateSkills < ActiveRecord::Migration[8.1]
  def change
    create_table :skills do |t|
      t.references :agent, foreign_key: true
      t.string :name, null: false
      t.string :slug, null: false
      t.text :instructions
      t.json :metadata
      t.boolean :enabled, default: true
      t.string :source

      t.timestamps
    end

    add_index :skills, :slug, unique: true
  end
end
