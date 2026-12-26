class AddModeratorToUsers < ActiveRecord::Migration[8.1]
  def change
    # Set from the server console. A moderator account is only for moderation (#73).
    add_column :users, :moderator, :boolean, null: false, default: false
  end
end
