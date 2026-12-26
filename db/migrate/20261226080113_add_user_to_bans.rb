class AddUserToBans < ActiveRecord::Migration[8.1]
  def change
    # A ban with no reader record is from the whole app, not one project.
    change_column_null :bans, :readership_id, true
    # Who's banned from the whole app. Empty for a project's ban, and once the account is deleted.
    add_reference :bans, :user, foreign_key: true, index: { unique: true, where: "lifted_at IS NULL" }
  end
end
