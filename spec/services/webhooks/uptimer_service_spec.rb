require "rails_helper"

RSpec.describe Webhooks::Adapters::UptimerAdapter do
  subject(:adapter) { described_class.new(raw_body: raw_body, headers: headers) }

  let!(:service) { create(:service) }
  let!(:endpoint) { create(:webhook_endpoint, service: service) }
  let(:raw_body) { payload.to_json }
  let(:signature) { generate_jwt(endpoint.secret, raw_body) }
  let(:headers) { { "X-UpTimer-Signature" => signature } }
  let(:payload) do
    {
      event: "check_result",
      timestamp: "2026-07-27T09:30:00+05:30",
      data: {
        event: "check_result",
        timestamp: "2026-07-27T09:30:00+05:30",
        monitor: { id: 5, name: "API Health", url: "https://api.example.com/health", status: "up" },
        data: {
          status: "up",
          status_code: 200,
          response_time: 142,
          checked_at: "2026-07-27T09:30:00+05:30",
          ssl_valid: true
        }
      }
    }
  end


  describe "#verify_signature" do
    context "with a valid signature" do
      it "returns true" do
        expect(adapter.verify_signature(endpoint.secret)).to be true
      end
    end

    context "with an invalid signature" do
      let(:headers) { { "X-UpTimer-Signature" => "bad" } }

      it "returns false" do
        expect(adapter.verify_signature(endpoint.secret)).to be false
      end
    end

    context "with a blank secret" do
      let(:headers) { {} }

      it "returns false" do
        expect(adapter.verify_signature(nil)).to be false
      end
    end
  end

  describe "#call" do
    it "returns a successful result" do
      expect(adapter.call).to be_success
    end

    it "normalizes the status" do
      expect(adapter.call.params[:status]).to eq("up")
    end

    it "extracts response_time_ms" do
      expect(adapter.call.params[:response_time_ms]).to eq(142)
    end

    it "extracts metadata" do
      expect(adapter.call.params[:metadata][:monitor_id]).to eq(5)
      expect(adapter.call.params[:metadata][:monitor_name]).to eq("API Health")
    end

    context "with invalid JSON" do
      let(:raw_body) { "not-json" }

      it "returns unsuccessful" do
        expect(adapter.call).not_to be_success
      end
    end

    context "with a down status" do
      let(:payload) do
        {
          event: "check_result",
          timestamp: "2026-07-27T09:30:00+05:30",
          data: {
            event: "check_result",
            timestamp: "2026-07-27T09:30:00+05:30",
            monitor: { id: 5, name: "API Health", url: "https://api.example.com/health", status: "down" },
            data: {
              status: "down",
              status_code: 503,
              response_time: 5000,
              checked_at: "2026-07-27T09:30:00+05:30",
              ssl_valid: true
            }
          }
        }
      end

      it "sets the status to down" do
        expect(adapter.call.params[:status]).to eq("down")
      end
    end

    context "with a status_change event" do
      let(:payload) do
        {
          event: "status_change",
          timestamp: "2026-07-27T09:30:00+05:30",
          data: {
            event: "status_change",
            timestamp: "2026-07-27T09:30:00+05:30",
            monitor: { id: 5, name: "API Health", url: "https://api.example.com/health", status: "up" },
            data: {
              previous_status: "down",
              new_status: "up",
              status_code: 200,
              response_time: 85,
              checked_at: "2026-07-27T09:30:00+05:30",
              ssl_valid: true
            }
          }
        }
      end

      it "sets the status from the data" do
        expect(adapter.call.params[:status]).to eq("up")
      end
    end
  end
end
