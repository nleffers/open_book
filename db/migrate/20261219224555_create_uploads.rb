class CreateUploads < ActiveRecord::Migration[8.1]
  def change
    create_table :uploads do |t|
      t.references :project, null: false, foreign_key: true
      t.string :status, null: false, default: "waiting"
      t.string :file_type, null: false
      t.text :html
      t.string :failure

      t.timestamps
    end
  end
end
