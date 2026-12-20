class CreateChapterReads < ActiveRecord::Migration[8.1]
  def change
    create_table :chapter_reads do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.references :chapter, null: false, foreign_key: true

      t.timestamps

      t.index [ :user_id, :chapter_id ], unique: true
    end
  end
end
