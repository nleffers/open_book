class CreateReaderships < ActiveRecord::Migration[8.1]
  def change
    create_table :readerships do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.references :user, foreign_key: true
      t.string :pseudonym, null: false
      t.datetime :removed_at

      t.timestamps

      t.index [ :project_id, :pseudonym ], unique: true
      t.index [ :project_id, :user_id ], unique: true, where: "removed_at IS NULL", name: "index_current_readerships_on_project_id_and_user_id"
    end
  end
end
