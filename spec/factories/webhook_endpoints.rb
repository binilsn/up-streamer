FactoryBot.define do
  factory :webhook_endpoint do
    service
    secret { SecureRandom.hex(32) }
    active { true }
  end
end
