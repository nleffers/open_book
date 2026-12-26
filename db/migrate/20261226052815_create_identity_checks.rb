class CreateIdentityChecks < ActiveRecord::Migration[8.1]
  def change
    # A moderator finding out who made a reported comment. Never deleted, so it's the log of every time.
    create_table :identity_checks do |t|
      t.references :reported_comment, null: false, foreign_key: true
      # Empty once the moderator's account is deleted.
      t.references :moderator, foreign_key: { to_table: :users }

      t.timestamps
    end
  end
end
