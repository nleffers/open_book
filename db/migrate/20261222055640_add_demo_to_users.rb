class AddDemoToUsers < ActiveRecord::Migration[8.1]
  def change
    # The demo accounts from db/seeds.rb, which can't change anything (#31).
    add_column :users, :demo, :boolean, null: false, default: false
  end
end
