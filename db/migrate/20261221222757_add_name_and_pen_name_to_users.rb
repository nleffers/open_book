class AddNameAndPenNameToUsers < ActiveRecord::Migration[8.1]
  def change
    # Accounts made before names existed are called "Test". The default is only for them: sign-up asks for a name.
    add_column :users, :name, :string, null: false, default: "Test"
    change_column_default :users, :name, from: "Test", to: nil
    add_column :users, :pen_name, :string
  end
end
