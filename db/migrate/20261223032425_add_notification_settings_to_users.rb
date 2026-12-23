class AddNotificationSettingsToUsers < ActiveRecord::Migration[8.1]
  def change
    # Set on the profile page, for every project the user reads (#67).
    add_column :users, :email_notifications, :boolean, null: false, default: true
    add_column :users, :in_app_notifications, :boolean, null: false, default: true
  end
end
