class CreateVotes < ActiveRecord::Migration[8.1]
  def change
    create_table :votes do |t|
      t.references :comment, null: false, foreign_key: true, index: false
      t.references :readership, null: false, foreign_key: true
      t.boolean :agree, null: false

      t.timestamps

      t.index [ :comment_id, :readership_id ], unique: true
    end
  end
end
