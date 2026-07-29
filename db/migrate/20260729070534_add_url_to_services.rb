class AddUrlToServices < ActiveRecord::Migration[8.1]
  def change
    add_column :services, :url, :string
  end
end
