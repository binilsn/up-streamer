FactoryBot.define do
  factory :webhook_endpoint do
    service
    secret { SecureRandom.hex(32) }
    active { true }
    provider { "uptimer" }

    trait :generic do
      provider { "generic" }
    end

    trait :builtin do
      provider { "builtin" }
      secret { nil }
    end
  end
end
