class RemovePenNameFromProjects < ActiveRecord::Migration[8.1]
  def change
    remove_column :projects, :pen_name, :string
  end
end
