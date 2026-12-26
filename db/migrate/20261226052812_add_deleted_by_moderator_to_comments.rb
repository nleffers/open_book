class AddDeletedByModeratorToComments < ActiveRecord::Migration[8.1]
  def change
    # Whether the note a deleted comment leaves says a moderator deleted it, or the commenter.
    add_column :comments, :deleted_by_moderator, :boolean, null: false, default: false
  end
end
