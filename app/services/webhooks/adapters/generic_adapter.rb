class Webhooks::Adapters::GenericAdapter < Webhooks::Adapters::BaseAdapter
  # Generic adapter accepts a standardized payload format:
  #   { status: "up|down|degraded",
  #     response_time_ms: 123,
  #     ssl_valid: true,
  #     ssl_expires_at: "2026-12-31T00:00:00Z",
  #     ssl_issuer: "Let's Encrypt",
  #     checked_at: "2026-07-29T10:00:00Z",
  #     monitor_id: "optional",
  #     monitor_name: "optional" }
  #
  # Signature uses HMAC-SHA256 of the raw body with the endpoint's secret.
  # Send the signature in the X-Signature-256 header.

  def verify_signature(secret)
    return false if @headers["X-Signature-256"].blank? || secret.blank?

    expected = OpenSSL::HMAC.hexdigest("SHA256", secret, @raw_body)
    ActiveSupport::SecurityUtils.secure_compare(expected, @headers["X-Signature-256"])
  end

  private

  def normalize_payload
    p = parsed_body

    params = {
      status: normalize_status(p["status"]),
      response_time_ms: p["response_time_ms"],
      ssl_valid: p["ssl_valid"],
      ssl_expires_at: p["ssl_expires_at"],
      ssl_issuer: p["ssl_issuer"],
      metadata: {
        monitor_id: p["monitor_id"],
        monitor_name: p["monitor_name"]
      }.compact_blank
    }

    params[:checked_at] = p["checked_at"] if p.key?("checked_at")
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
