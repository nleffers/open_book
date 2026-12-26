class CreateBans < ActiveRecord::Migration[8.1]
  def change
    # Someone banned from a project (#73), by the pseudonym they had there. Lifting a ban keeps the record.
    create_table :bans do |t|
      t.references :readership, null: false, foreign_key: true
      # What a moderator banned them for. Empty if the project's writer made the ban.
      t.references :reported_comment, foreign_key: true
      # Kept when a banned account is deleted, so that signing up again with the same address doesn't get around the ban.
      t.string :email_address_digest
      t.text :reason, null: false
      t.text :appeal
      t.datetime :appealed_at
      # When the moderators' daily email counted the appeal.
      t.datetime :appeal_emailed_at
      t.datetime :turned_down_at
      t.datetime :lifted_at

      t.timestamps

      # One at a time from the writer, and one from the moderators.
      t.index :readership_id, unique: true, where: "lifted_at IS NULL AND reported_comment_id IS NULL", name: "index_current_bans_by_writers"
      t.index :readership_id, unique: true, where: "lifted_at IS NULL AND reported_comment_id IS NOT NULL", name: "index_current_bans_by_moderators"
    end
  end
end
