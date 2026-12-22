class AddSupportToUsers < ActiveRecord::Migration[8.1]
  def change
    # Set from the server console. A support account is only for support (#29).
    add_column :users, :support, :boolean, null: false, default: false
  end
end
