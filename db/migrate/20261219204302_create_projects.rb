class CreateProjects < ActiveRecord::Migration[8.1]
  def change
    create_table :projects do |t|
      t.references :writer, null: false, foreign_key: { to_table: :users }
      t.string :title, null: false
      t.text :description
      t.references :series, foreign_key: true, index: false
      t.integer :series_position
      t.integer :last_draft_number, null: false, default: 0

      t.timestamps

      t.index [ :series_id, :series_position ], unique: true
    end
  end
end
