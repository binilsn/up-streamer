require "rails_helper"

RSpec.describe Webhooks::UptimerService do
  let!(:service) { create(:service) }
  let!(:endpoint) { create(:webhook_endpoint, service: service) }
  let(:token) { endpoint.token }
  let(:secret) { endpoint.secret }

  let(:payload) do
    {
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
  end

  let(:raw_body) { payload.to_json }
  let(:signature) { generate_jwt(secret, raw_body) }

  describe "#call" do
    context "with a valid webhook" do
      it "is successful" do
        result = described_class.new(token: token, raw_body: raw_body, signature_header: signature).call
        expect(result).to be_success
      end

      it "creates a server check" do
        expect {
          described_class.new(token: token, raw_body: raw_body, signature_header: signature).call
        }.to change(ServerCheck, :count).by(1)
      end

      it "ties the check to the correct service" do
        result = described_class.new(token: token, raw_body: raw_body, signature_header: signature).call
        expect(result.server_check.service).to eq(service)
      end

      it "sets the correct status" do
        result = described_class.new(token: token, raw_body: raw_body, signature_header: signature).call
        expect(result.server_check.status).to eq("up")
      end

      it "sets the response time" do
        result = described_class.new(token: token, raw_body: raw_body, signature_header: signature).call
        expect(result.server_check.response_time_ms).to eq(142)
      end

      it "sets ssl_valid" do
        result = described_class.new(token: token, raw_body: raw_body, signature_header: signature).call
        expect(result.server_check.ssl_valid).to be true
      end

      it "updates last_received_at on the endpoint" do
        expect {
          described_class.new(token: token, raw_body: raw_body, signature_header: signature).call
        }.to change { endpoint.reload.last_received_at }.from(nil)
      end

      it "clears last_error" do
        endpoint.update!(last_error: "previous error")
        described_class.new(token: token, raw_body: raw_body, signature_header: signature).call
        expect(endpoint.reload.last_error).to be_nil
      end
    end

    context "when the endpoint is not found" do
      it "returns not_found" do
        result = described_class.new(token: "invalid-token", raw_body: raw_body, signature_header: signature).call
        expect(result).not_to be_success
        expect(result.errors).to include("not_found")
      end
    end

    context "when the endpoint is inactive" do
      before { endpoint.update!(active: false) }

      it "returns inactive error" do
        result = described_class.new(token: token, raw_body: raw_body, signature_header: signature).call
        expect(result).not_to be_success
        expect(result.errors).to include("inactive")
      end
    end

    context "when the signature is invalid" do
      it "returns invalid_signature" do
        result = described_class.new(token: token, raw_body: raw_body, signature_header: "bad-signature").call
        expect(result).not_to be_success
        expect(result.errors).to include("invalid_signature")
      end
    end

    context "when the body is not valid JSON" do
      it "returns invalid_json" do
        result = described_class.new(token: token, raw_body: "not-json", signature_header: signature).call
        expect(result).not_to be_success
        expect(result.errors).to include("invalid_json")
      end
    end

    context "with a down status" do
      let(:payload) do
        {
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
      end

      it "sets the status to down" do
        result = described_class.new(token: token, raw_body: raw_body, signature_header: generate_jwt(secret, raw_body)).call
        expect(result.server_check.status).to eq("down")
      end
    end

    context "with a status_change event" do
      let(:payload) do
        {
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
      end

      it "creates a server check" do
        expect {
          described_class.new(token: token, raw_body: raw_body, signature_header: generate_jwt(secret, raw_body)).call
        }.to change(ServerCheck, :count).by(1)
      end

      it "sets the status from new_status" do
        result = described_class.new(token: token, raw_body: raw_body, signature_header: generate_jwt(secret, raw_body)).call
        expect(result.server_check.status).to eq("up")
      end
    end

    context "when ServerCheckIngestionService fails" do
      before do
        allow_any_instance_of(ServerCheckIngestionService).to receive(:call).and_return(
          ServerCheckIngestionService::Result.new(success?: false, server_check: nil, errors: [ "validation failed" ])
        )
      end

      it "returns unsuccessful" do
        result = described_class.new(token: token, raw_body: raw_body, signature_header: signature).call
        expect(result).not_to be_success
      end

      it "records the error on the endpoint" do
        described_class.new(token: token, raw_body: raw_body, signature_header: signature).call
        expect(endpoint.reload.last_error).to be_present
      end
    end
  end
end
