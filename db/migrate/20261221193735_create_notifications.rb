class CreateNotifications < ActiveRecord::Migration[8.1]
  def change
    create_table :notifications do |t|
      t.references :readership, null: false, foreign_key: true
      t.references :draft, null: false, foreign_key: true
      t.boolean :new_draft, null: false, default: false
      t.datetime :read_at

      t.timestamps
    end
  end
end
