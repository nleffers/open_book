class AddPenNameToProjects < ActiveRecord::Migration[8.1]
  def change
    add_column :projects, :pen_name, :string
  end
end
