class WebhookEndpoint < ApplicationRecord
  PROVIDERS = %w[uptimer generic builtin].freeze

  belongs_to :service

  has_secure_token :token

  validates :token, uniqueness: true
  validates :provider, presence: true, inclusion: { in: PROVIDERS }

  scope :active, -> { where(active: true) }
  scope :uptimer, -> { where(provider: "uptimer") }
  scope :generic, -> { where(provider: "generic") }
  scope :builtin, -> { where(provider: "builtin") }
end
