class CreateSeries < ActiveRecord::Migration[8.1]
  def change
    create_table :series do |t|
      t.references :writer, null: false, foreign_key: { to_table: :users }
      t.string :title, null: false

      t.timestamps
    end
  end
end
