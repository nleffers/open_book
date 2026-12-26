class CreateReportedComments < ActiveRecord::Migration[8.1]
  def change
    # A comment people have reported, for the moderators (#84). There's one for each comment, however many people report it.
    # It outlives the comment, its project and the commenter's account, so deleting one of them doesn't get rid of it.
    create_table :reported_comments do |t|
      t.references :comment, index: { unique: true }, foreign_key: true
      t.references :project, foreign_key: true
      t.references :commenter, foreign_key: { to_table: :users }
      # Empty if the writer made the comment.
      t.string :pseudonym
      t.datetime :closed_at

      t.timestamps
    end
  end
end
