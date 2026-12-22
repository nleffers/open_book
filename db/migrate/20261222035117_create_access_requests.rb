class CreateAccessRequests < ActiveRecord::Migration[8.1]
  def change
    # Support asking to see a user's account, and the user's answer. Never deleted, so it's the log of every grant.
    create_table :access_requests do |t|
      # Empty once the account is deleted, so the record stays.
      t.references :user, foreign_key: true
      t.references :support_user, foreign_key: { to_table: :users }
      t.datetime :allowed_at
      t.datetime :dismissed_at

      t.timestamps
    end
  end
end
