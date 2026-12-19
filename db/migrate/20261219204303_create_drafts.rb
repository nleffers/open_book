class CreateDrafts < ActiveRecord::Migration[8.1]
  def change
    create_table :drafts do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.integer :number, null: false

      t.timestamps

      t.index [ :project_id, :number ], unique: true
    end
  end
end
