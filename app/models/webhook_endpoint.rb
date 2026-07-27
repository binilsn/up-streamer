class WebhookEndpoint < ApplicationRecord
  belongs_to :service

  has_secure_token :token

  validates :token, uniqueness: true

  scope :active, -> { where(active: true) }
end
