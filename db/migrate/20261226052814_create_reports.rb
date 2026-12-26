class CreateReports < ActiveRecord::Migration[8.1]
  def change
    # One person reporting a comment.
    create_table :reports do |t|
      t.references :reported_comment, null: false, foreign_key: true
      # Empty once the account is deleted.
      t.references :reporter, foreign_key: { to_table: :users }
      # What the comment said then, since the commenter can edit it.
      t.text :body, null: false
      t.text :note
      # When the moderators' daily email counted it.
      t.datetime :emailed_at

      t.timestamps
    end
  end
end
