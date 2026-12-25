class AddReadAtToComments < ActiveRecord::Migration[8.1]
  def change
    add_column :comments, :read_at, :datetime
  end
end
