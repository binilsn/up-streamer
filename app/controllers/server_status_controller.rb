class ServerStatusController < ApplicationController
  def index
    @services = Service.includes(:webhook_endpoints).order(:name)

    @service_statuses = @services.map do |service|
      latest_check = service.server_checks.recent.first
      endpoint = service.webhook_endpoints.active.first

      # Count consecutive failures from recent checks
      recent_checks = service.server_checks.recent.limit(endpoint&.fail_threshold || 3)
      consecutive_failures = recent_checks.take_while { |c| c.down? || c.degraded? }.size

      {
        service: service,
        endpoint: endpoint,
        status: latest_check&.status || "unknown",
        response_time_ms: latest_check&.response_time_ms,
        last_checked_at: latest_check&.checked_at,
        consecutive_failures: consecutive_failures,
        checks_24h: service.server_checks.where("checked_at > ?", 24.hours.ago).count
      }
    end
  end
end
