module WebhookHelpers
  def generate_jwt(secret, raw_body)
    payload = {
      event: "check_result",
      iat: Time.current.to_i,
      body_sha256: Digest::SHA256.hexdigest(raw_body)
    }
    JWT.encode(payload, secret, "HS256")
  end
end

RSpec.configure do |config|
  config.include WebhookHelpers
end
