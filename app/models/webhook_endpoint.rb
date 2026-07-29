class WebhookEndpoint < ApplicationRecord
  PROVIDERS = %w[uptimer generic builtin].freeze

  belongs_to :service

  has_secure_token :token

  validates :token, uniqueness: true
  validates :provider, presence: true, inclusion: { in: PROVIDERS }

  before_validation :deactivate_others, if: :active_changed_to_true?
  validate :single_active_per_service, if: :active?

  scope :active, -> { where(active: true) }
  scope :uptimer, -> { where(provider: "uptimer") }
  scope :generic, -> { where(provider: "generic") }
  scope :builtin, -> { where(provider: "builtin") }

  def uptimer?
    provider == "uptimer"
  end

  def generic?
    provider == "generic"
  end

  def builtin?
    provider == "builtin"
  end

  private

  def single_active_per_service
    if service.webhook_endpoints.active.where.not(id: id).exists?
      errors.add(:base, "only one active endpoint allowed per service")
    end
  end

  def active_changed_to_true?
    active? && (new_record? || active_changed?)
  end

  def deactivate_others
    service.webhook_endpoints.active.where.not(id: id).update_all(active: false)
  end
end
