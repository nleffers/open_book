class AddUnitToDrafts < ActiveRecord::Migration[8.1]
  def change
    add_column :drafts, :unit, :string, default: "chapter", null: false
  end
end
