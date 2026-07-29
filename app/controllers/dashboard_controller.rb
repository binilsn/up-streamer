class DashboardController < ApplicationController
  def index
    @services = Service.active.includes(:server_checks)
    @active_services_count = @services.count
    @total_logs_24h = Log.since(24.hours.ago).count
    @total_logs_trend = compute_trend

    # Server check metrics
    latest_checks = ServerCheck.latest_per_service.to_a
    @services_down = latest_checks.count { |c| c.status == "down" }
    @services_degraded = latest_checks.count { |c| c.status == "degraded" }
    @server_checks_24h = ServerCheck.where("checked_at > ?", 24.hours.ago).count
    @avg_response_time = ServerCheck.where("checked_at > ?", 1.hour.ago)
                                    .where.not(response_time_ms: nil)
                                    .average(:response_time_ms)&.round

    # Server check alerts for banner
    @server_check_alerts = Alert.server_check.active.unresolved
                                .includes(:service).recent.limit(5)
  end

  private

  def compute_trend
    current = Log.since(24.hours.ago).count
    previous = Log.since(48.hours.ago).until(24.hours.ago).count
    return 0.0 if previous.zero?
    ((current - previous).to_f / previous * 100).round(1)
  end
end
