class CreateChannels < ActiveRecord::Migration[8.1]
  def change
    create_table :channels do |t|
      t.references :agent, null: false, foreign_key: true
      t.string :platform, null: false
      t.string :status, default: "active"
      t.json :config

      t.timestamps
    end
  end
end
