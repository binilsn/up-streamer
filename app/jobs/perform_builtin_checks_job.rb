class PerformBuiltinChecksJob < ApplicationJob
  queue_as :default

  def perform
    WebhookEndpoint.builtin.active.find_each do |endpoint|
      BuiltinCheckService.new(endpoint: endpoint).call
    rescue StandardError => e
      Rails.logger.error("[BuiltinCheck] Error checking #{endpoint.service&.name || endpoint.id}: #{e.message}")
    end
  end
end
