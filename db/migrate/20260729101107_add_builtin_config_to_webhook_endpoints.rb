class AddBuiltinConfigToWebhookEndpoints < ActiveRecord::Migration[8.1]
  def change
    add_column :webhook_endpoints, :timeout_seconds, :integer, default: 10, null: false
    add_column :webhook_endpoints, :fail_threshold, :integer, default: 3, null: false
  end
end
