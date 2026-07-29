class Webhooks::Adapters::UptimerAdapter < Webhooks::Adapters::BaseAdapter
  # UpTimer sends payloads shaped like:
  #   { event: "check_result", timestamp: "...",
  #     data: { monitor: { id:, name:, url:, status: },
  #             data: { status:, status_code:, response_time:, checked_at:, ssl_valid: } } }

  def verify_signature(secret)
    return false if @headers["X-UpTimer-Signature"].blank? || secret.blank?

    claims = JWT.decode(@headers["X-UpTimer-Signature"], secret, true, { algorithm: "HS256" }).first

    expected_sha = Digest::SHA256.hexdigest(@raw_body)
    claims["body_sha256"] == expected_sha
  rescue JWT::DecodeError, JWT::ExpiredSignature
    false
  end

  private

  def normalize_payload
    data = parsed_body.dig("data", "data") || {}
    monitor = parsed_body.dig("data", "monitor") || {}

    params = {
      status: normalize_status(data["status"] || monitor["status"]),
      response_time_ms: data["response_time"],
      ssl_valid: data["ssl_valid"],
      metadata: {
        monitor_id: monitor["id"],
        monitor_name: monitor["name"],
        monitor_url: monitor["url"],
        status_code: data["status_code"],
        event: parsed_body["event"],
        webhook_timestamp: parsed_body["timestamp"]
      }.compact_blank
    }

    params[:checked_at] = data["checked_at"] if data.key?("checked_at")
    params
  end

  def normalize_status(status)
    case status.to_s.downcase
    when "down" then "down"
    when "degraded" then "degraded"
    else "up"
    end
  end
end
