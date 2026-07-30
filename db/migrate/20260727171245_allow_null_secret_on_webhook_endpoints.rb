class AllowNullSecretOnWebhookEndpoints < ActiveRecord::Migration[8.1]
  def change
    change_column_null :webhook_endpoints, :secret, true
  end
end
