class AddNotesToDrafts < ActiveRecord::Migration[8.1]
  def change
    add_column :drafts, :notes, :text
  end
end
