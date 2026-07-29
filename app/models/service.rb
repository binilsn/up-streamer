class Service < ApplicationRecord
  has_secure_token :access_token
  has_many :logs, dependent: :destroy
  has_many :alert_rules, dependent: :destroy
  has_many :alerts, dependent: :destroy
  has_many :server_checks, dependent: :delete_all
  has_many :webhook_endpoints, dependent: :destroy

  before_create :set_defaults

  validates :name, presence: true, uniqueness: true
  validates :url, format: { with: URI::DEFAULT_PARSER.make_regexp, allow_blank: true }

  scope :active, -> { where(active: true) }
  scope :with_builtin_checks, -> { active.joins(:webhook_endpoints).where(webhook_endpoints: { provider: "builtin", active: true }) }

  private

  def set_defaults
    self.active = true if active.nil?
  end
end
