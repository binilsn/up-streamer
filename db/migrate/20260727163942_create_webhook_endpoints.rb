class CreateWebhookEndpoints < ActiveRecord::Migration[8.1]
  def change
    create_table :webhook_endpoints do |t|
      t.references :service, null: false, foreign_key: true
      t.string :token, null: false
      t.string :secret, null: false
      t.integer :monitor_id
      t.string :monitor_name
      t.boolean :active, default: true, null: false
      t.datetime :last_received_at
      t.text :last_error

      t.timestamps
    end

    add_index :webhook_endpoints, :token, unique: true
  end
end
