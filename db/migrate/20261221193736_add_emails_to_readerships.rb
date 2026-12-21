class AddEmailsToReaderships < ActiveRecord::Migration[8.1]
  def change
    add_column :readerships, :emails, :boolean, null: false, default: true
  end
end
