class ServerCheckAlertService
  Result = Struct.new(:alert_created?, :alert_resolved?, :alert, keyword_init: true)

  def initialize(service:, server_check:)
    @service = service
    @server_check = server_check
  end

  def call
    if @server_check.down? || @server_check.degraded?
      create_or_update_alert
    elsif @server_check.up?
      resolve_existing_alerts
    end
  end

  private

  def create_or_update_alert
    existing = Alert.server_check.active.unresolved.find_by(service: @service)

    if existing
      # Update existing alert with latest info
      existing.update!(
        description: alert_description,
        metadata: existing.metadata.merge(
          server_check_id: @server_check.id,
          status: @server_check.status,
          response_time_ms: @server_check.response_time_ms,
          checked_at: @server_check.checked_at
        )
      )
      broadcast_alert(existing)
      Result.new(alert_created?: false, alert_resolved?: false, alert: existing)
    else
      alert = Alert.create!(
        service: @service,
        source: "server_check",
        title: "#{@service.name} is #{@server_check.status.upcase}",
        description: alert_description,
        severity: @server_check.down? ? "critical" : "high",
        status: "active",
        triggered_at: Time.current,
        metadata: {
          server_check_id: @server_check.id,
          status: @server_check.status,
          response_time_ms: @server_check.response_time_ms,
          checked_at: @server_check.checked_at&.iso8601
        }
      )
      broadcast_alert(alert)
      Result.new(alert_created?: true, alert_resolved?: false, alert: alert)
    end
  end

  def resolve_existing_alerts
    alerts = Alert.server_check.active.unresolved.where(service: @service)
    alerts.each do |alert|
      alert.resolve!
      broadcast_resolution(alert)
    end
    Result.new(alert_created?: false, alert_resolved?: alerts.any?, alert: alerts.first)
  end

  def alert_description
    "Server check returned #{@server_check.status} (response time: #{@server_check.response_time_ms || 'N/A'}ms)"
  end

  def broadcast_alert(alert)
    payload = {
      id: alert.id,
      title: alert.title,
      description: alert.description,
      severity: alert.severity,
      status: alert.status,
      source: "server_check",
      triggered_at: alert.triggered_at.iso8601(3),
      service: @service.name,
      response_time_ms: @server_check.response_time_ms
    }

    ActionCable.server.broadcast("alerts", payload)
    ActionCable.server.broadcast("dashboard_metrics", {
      services_down: ServerCheck.latest_per_service.count { |c| c.status == "down" },
      services_degraded: ServerCheck.latest_per_service.count { |c| c.status == "degraded" },
      active_alerts: Alert.active.count
    })
  end

  def broadcast_resolution(alert)
    payload = {
      id: alert.id,
      title: alert.title,
      description: "#{@service.name} is back UP",
      severity: alert.severity,
      status: "resolved",
      source: "server_check",
      triggered_at: alert.triggered_at.iso8601(3),
      resolved_at: Time.current.iso8601(3),
      service: @service.name
    }

    ActionCable.server.broadcast("alerts", payload)
    ActionCable.server.broadcast("dashboard_metrics", {
      services_down: ServerCheck.latest_per_service.count { |c| c.status == "down" },
      services_degraded: ServerCheck.latest_per_service.count { |c| c.status == "degraded" },
      active_alerts: Alert.active.count
    })
  end
end
