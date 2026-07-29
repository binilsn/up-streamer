class AddProviderToWebhookEndpoints < ActiveRecord::Migration[8.1]
  def change
    add_column :webhook_endpoints, :provider, :string, default: "uptimer", null: false
    add_index :webhook_endpoints, :provider
  end
end
