class AddSecondStepAtToSessions < ActiveRecord::Migration[8.1]
  def change
    add_column :sessions, :second_step_at, :datetime
  end
end
