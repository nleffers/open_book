class CreateComments < ActiveRecord::Migration[8.1]
  def change
    create_table :comments do |t|
      t.references :chapter, null: false, foreign_key: true
      t.references :readership, foreign_key: true
      t.text :body, null: false
      t.integer :start_offset, null: false
      t.integer :end_offset, null: false

      t.timestamps
    end
  end
end
