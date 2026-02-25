class CreateToolApprovals < ActiveRecord::Migration[8.1]
  def change
    create_table :tool_approvals do |t|
      t.references :agent, null: false, foreign_key: true
      t.string :tool_name, null: false
      t.string :pattern
      t.string :decision, null: false
      t.string :reason

      t.timestamps
    end

    add_index :tool_approvals, [ :agent_id, :tool_name ]
  end
end
