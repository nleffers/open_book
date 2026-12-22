class CreatePostings < ActiveRecord::Migration[8.1]
  def change
    create_table :postings do |t|
      t.references :chapter, null: false, foreign_key: true, index: { unique: true }
      t.string :title
      t.boolean :show_pen_name, null: false, default: false

      t.timestamps

      # Open Mic lists the newest first.
      t.index :created_at
    end
  end
end
