require "rails_helper"

RSpec.describe Webhooks::Adapters::GenericAdapter do
  subject(:adapter) { described_class.new(raw_body: raw_body, headers: headers) }

  let(:secret) { SecureRandom.hex(32) }
  let(:raw_body) { payload.to_json }
  let(:sig) { OpenSSL::HMAC.hexdigest("SHA256", secret, raw_body) }
  let(:headers) { { "X-Signature-256" => sig } }
  let(:payload) do
    {
      status: "up",
      response_time_ms: 142,
      ssl_valid: true,
      checked_at: "2026-07-29T10:00:00Z"
    }
  end


  describe "#verify_signature" do
    context "with a valid signature" do
      it "returns true" do
        expect(adapter.verify_signature(secret)).to be true
      end
    end

    context "with an invalid signature" do
      let(:headers) { { "X-Signature-256" => "bad" } }

      it "returns false" do
        expect(adapter.verify_signature(secret)).to be false
      end
    end

    context "with a blank header" do
      let(:headers) { {} }

      it "returns false" do
        expect(adapter.verify_signature(secret)).to be false
      end
    end
  end

  describe "#call" do
    it "returns a successful result" do
      expect(adapter.call).to be_success
    end

    it "extracts status" do
      expect(adapter.call.params[:status]).to eq("up")
    end

    it "extracts response_time_ms" do
      expect(adapter.call.params[:response_time_ms]).to eq(142)
    end

    context "with a down status" do
      let(:payload) { { status: "down", response_time_ms: 5000 } }

      it "sets the status to down" do
        expect(adapter.call.params[:status]).to eq("down")
      end
    end

    context "with invalid JSON" do
      let(:raw_body) { "not-json" }

      it "returns unsuccessful" do
        expect(adapter.call).not_to be_success
      end
    end

    context "with extra metadata fields" do
      let(:payload) do
        {
          status: "degraded",
          response_time_ms: 2500,
          monitor_id: "custom-1",
          monitor_name: "Custom Monitor"
        }
      end

      it "includes monitor_id in metadata" do
        expect(adapter.call.params[:metadata][:monitor_id]).to eq("custom-1")
      end

      it "includes monitor_name in metadata" do
        expect(adapter.call.params[:metadata][:monitor_name]).to eq("Custom Monitor")
      end
    end
  end
end
