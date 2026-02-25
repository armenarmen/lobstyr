class CreateAgents < ActiveRecord::Migration[8.1]
  def change
    create_table :agents do |t|
      t.string :name, null: false
      t.text :soul
      t.text :heartbeat_instructions
      t.integer :heartbeat_interval_minutes, default: 30
      t.boolean :heartbeat_enabled, default: false
      t.string :primary_model
      t.string :heartbeat_model
      t.json :model_config
      t.integer :autonomy_level, default: 0, null: false

      t.timestamps
    end
  end
end
