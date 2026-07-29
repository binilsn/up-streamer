require "net/http"
require "uri"
require "openssl"

class BuiltinCheckService
  Result = Struct.new(:success?, :server_check, :error, keyword_init: true)

  def initialize(endpoint:)
    @endpoint = endpoint
    @service = endpoint.service
    @timeout = endpoint.timeout_seconds || 10
  end

  def call
    return Result.new(success?: false, error: "Service has no URL configured") if @service.url.blank?

    uri = URI.parse(@service.url)
    start_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    response = perform_request(uri)
    response_time_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - start_time) * 1000).round

    ssl_info = extract_ssl_info(uri)

    status = if response.is_a?(Net::HTTPSuccess)
               "up"
    elsif response.is_a?(Net::HTTPRedirection)
               "up"
    elsif response.is_a?(Net::HTTPServerError)
               "degraded"
    else
               "degraded"
    end

    result = ServerCheckIngestionService.new(
      token: @service.access_token,
      params: {
        status: status,
        response_time_ms: response_time_ms,
        ssl_valid: ssl_info[:valid],
        ssl_issuer: ssl_info[:issuer],
        ssl_expires_at: ssl_info[:expires_at],
        checked_at: Time.current,
        metadata: {
          source: "builtin",
          target_url: @service.url,
          status_code: response.code,
          endpoint_id: @endpoint.id
        }
      }
    ).call

    @endpoint.update!(last_received_at: Time.current, last_error: nil) if result.success?
    Result.new(success?: result.success?, server_check: result.server_check, error: nil)
  rescue Net::OpenTimeout, Net::ReadTimeout => e
    handle_error("timeout", e)
  rescue Errno::ECONNREFUSED => e
    handle_error("connection_refused", e)
  rescue Errno::ECONNRESET => e
    handle_error("connection_reset", e)
  rescue SocketError => e
    handle_error("dns_error", e)
  rescue StandardError => e
    handle_error("unexpected_error", e)
  end

  private

  def perform_request(uri)
    http = Net::HTTP.new(uri.host, uri.port)
    http.open_timeout = @timeout
    http.read_timeout = @timeout

    if uri.scheme == "https"
      http.use_ssl = true
      http.verify_mode = OpenSSL::SSL::VERIFY_PEER
    end

    request = Net::HTTP::Get.new(uri.request_uri)
    request["User-Agent"] = "UpStreamer-BuiltinCheck/1.0"

    http.request(request)
  end

  def extract_ssl_info(uri)
    return {} unless uri.scheme == "https"

    tcp_socket = TCPSocket.new(uri.host, uri.port)
    ssl_socket = OpenSSL::SSL::SSLSocket.new(tcp_socket)
    ssl_socket.connect
    cert = ssl_socket.peer_cert
    ssl_socket.close
    tcp_socket.close

    {
      valid: cert.present?,
      issuer: cert&.issuer&.to_s&.truncate(200),
      expires_at: cert&.not_after
    }
  rescue StandardError
    { valid: false }
  end

  def handle_error(error_type, exception)
    result = ServerCheckIngestionService.new(
      token: @service.access_token,
      params: {
        status: "down",
        checked_at: Time.current,
        metadata: {
          source: "builtin",
          target_url: @service.url,
          error: "#{error_type}: #{exception.message}",
          endpoint_id: @endpoint.id
        }
      }
    ).call

    @endpoint.update!(last_received_at: Time.current, last_error: "#{error_type}: #{exception.message}")
    Result.new(success?: result.success?, server_check: result.server_check, error: error_type)
  end
end
