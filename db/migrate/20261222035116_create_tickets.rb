class CreateTickets < ActiveRecord::Migration[8.1]
  def change
    create_table :tickets do |t|
      # Who reported it, if they were signed in. Otherwise the address they gave.
      t.references :user, foreign_key: true
      t.string :email_address
      t.text :body, null: false
      t.datetime :closed_at

      t.timestamps
    end
  end
end
