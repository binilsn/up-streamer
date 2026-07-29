class ChangeDefaultProviderOnWebhookEndpoints < ActiveRecord::Migration[8.1]
  def change
    change_column_default :webhook_endpoints, :provider, from: "uptimer", to: "builtin"
  end
end
