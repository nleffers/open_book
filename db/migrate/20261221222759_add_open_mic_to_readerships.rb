class AddOpenMicToReaderships < ActiveRecord::Migration[8.1]
  def change
    # A reader who came from Open Mic, rather than an invite. It gives them no access to the project.
    add_column :readerships, :open_mic, :boolean, null: false, default: false
  end
end
