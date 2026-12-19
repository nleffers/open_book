class CreateChapters < ActiveRecord::Migration[8.1]
  def change
    create_table :chapters do |t|
      t.references :draft, null: false, foreign_key: true, index: false
      t.integer :position, null: false
      t.string :title
      t.text :body_html, null: false
      t.boolean :viewable, null: false, default: false

      t.timestamps

      t.index [ :draft_id, :position ], unique: true
    end
  end
end
