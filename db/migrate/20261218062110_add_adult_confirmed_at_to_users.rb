class AddAdultConfirmedAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :adult_confirmed_at, :datetime, null: false
  end
end
