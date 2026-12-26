class AddEmailAddressConfirmedAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :email_address_confirmed_at, :datetime

    # Accounts from before this count as confirmed, or nobody could sign in (#125).
    up_only { execute "UPDATE users SET email_address_confirmed_at = created_at" }
  end
end
