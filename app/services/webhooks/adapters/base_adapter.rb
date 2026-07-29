class Webhooks::Adapters::BaseAdapter
  Result = Struct.new(:success?, :params, :errors, keyword_init: true)

  def initialize(raw_body:, headers:)
    @raw_body = raw_body
    @headers = headers
  end

  # Subclasses must implement:
  #   def normalize_payload  → Hash with keys: status, response_time_ms, ssl_valid, ssl_expires_at, checked_at, metadata
  #   def verify_signature(secret)  → Boolean

  def call
    return Result.new(success?: false, errors: [ "invalid_json" ]) unless parsed_body

    Result.new(success?: true, params: normalize_payload, errors: nil)
  end

  private

  def parsed_body
    @parsed_body ||= JSON.parse(@raw_body)
  rescue JSON::ParserError
    nil
  end
end
