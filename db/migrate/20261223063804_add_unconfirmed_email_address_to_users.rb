class AddUnconfirmedEmailAddressToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :unconfirmed_email_address, :string
  end
end
