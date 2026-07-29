require "rails_helper"

RSpec.describe WebhookEndpoint do
  let(:service) { create(:service) }

  describe "validations" do
    it "allows one active endpoint per service" do
      create(:webhook_endpoint, service: service, active: true)
      second = build(:webhook_endpoint, service: service, active: true)
      expect(second).not_to be_valid
      expect(second.errors[:base]).to include("only one active endpoint allowed per service")
    end

    it "allows multiple inactive endpoints per service" do
      create(:webhook_endpoint, service: service, active: false)
      second = build(:webhook_endpoint, service: service, active: false)
      expect(second).to be_valid
    end

    it "allows active endpoints on different services" do
      create(:webhook_endpoint, service: service, active: true)
      other = build(:webhook_endpoint, service: create(:service), active: true)
      expect(other).to be_valid
    end
  end

  describe "deactivating others" do
    it "deactivates existing active endpoints when a new one is created" do
      existing = create(:webhook_endpoint, service: service, active: true)
      create(:webhook_endpoint, service: service, active: true)
      expect(existing.reload.active).to be false
    end
  end
end
