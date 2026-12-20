class CreateInvitations < ActiveRecord::Migration[8.1]
  def change
    create_table :invitations do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.string :email_address, null: false

      t.timestamps

      t.index [ :project_id, :email_address ], unique: true
    end
  end
end
