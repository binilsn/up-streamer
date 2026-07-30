class Webhooks::UptimerService
  Result = Struct.new(:success?, :server_check, :errors, keyword_init: true)

  def initialize(token:, raw_body:, signature_header:)
    @token = token
    @raw_body = raw_body
    @signature_header = signature_header
  end

  def call
    endpoint = WebhookEndpoint.includes(:service).find_by(token: @token)
    return Result.new(success?: false, errors: [ "not_found" ]) unless endpoint
    return Result.new(success?: false, errors: [ "inactive" ]) unless endpoint.active?

    payload = parse_payload
    return Result.new(success?: false, errors: [ "invalid_json" ]) unless payload

    unless verify_signature(endpoint.secret, payload)
      endpoint.update!(last_error: "Signature verification failed")
      return Result.new(success?: false, errors: [ "invalid_signature" ])
    end

    params = map_to_server_check_params(payload)
    result = ServerCheckIngestionService.new(token: endpoint.service.access_token, params: params).call

    if result.success?
      endpoint.update!(last_received_at: Time.current, last_error: nil)
      Result.new(success?: true, server_check: result.server_check, errors: nil)
    else
      endpoint.update!(last_error: result.errors&.join(", "))
      Result.new(success?: false, server_check: nil, errors: result.errors)
    end
  end

  private

  def parse_payload
    JSON.parse(@raw_body)
  rescue JSON::ParserError
    nil
  end

  def verify_signature(secret, payload)
    return false if @signature_header.blank? || secret.blank?

    claims = JWT.decode(@signature_header, secret, true, { algorithm: "HS256" }).first

    expected_sha = Digest::SHA256.hexdigest(@raw_body)
    claims["body_sha256"] == expected_sha
  rescue JWT::DecodeError, JWT::ExpiredSignature
    false
  end

  def map_to_server_check_params(payload)
    data = payload.dig("data", "data") || {}
    monitor = payload.dig("data", "monitor") || {}

    {
      status: normalize_status(data["status"] || monitor["status"]),
      response_time_ms: data["response_time"],
      ssl_valid: data["ssl_valid"],
      checked_at: data["checked_at"],
      metadata: {
        monitor_id: monitor["id"],
        monitor_name: monitor["name"],
        monitor_url: monitor["url"],
        status_code: data["status_code"],
        event: payload["event"],
        webhook_timestamp: payload["timestamp"]
      }.compact_blank
    }
  end

  def normalize_status(status)
    case status.to_s.downcase
    when "down" then "down"
    when "degraded" then "degraded"
    else "up"
    end
  end
end
