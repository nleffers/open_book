class AddColorSchemeToUsers < ActiveRecord::Migration[8.1]
  def change
    # What the browser is told: follow the device (both), or only light or only dark (#78).
    add_column :users, :color_scheme, :string, default: "light dark", null: false
  end
end
