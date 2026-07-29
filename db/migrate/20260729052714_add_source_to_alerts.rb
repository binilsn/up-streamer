class AddSourceToAlerts < ActiveRecord::Migration[8.1]
  def change
    add_column :alerts, :source, :string, default: "log", null: false
    add_index :alerts, :source
  end
end
