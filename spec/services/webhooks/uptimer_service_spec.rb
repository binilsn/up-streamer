require "rails_helper"

RSpec.describe Webhooks::UptimerService do
  let!(:service) { create(:service) }
  let!(:endpoint) { create(:webhook_endpoint, service: service) }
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

  def call_service(token: endpoint.token, body: payload.to_json, signature: generate_jwt(endpoint.secret, payload.to_json))
    described_class.new(token: token, raw_body: body, signature_header: signature).call
  end

  describe "#call" do
    context "with a valid webhook" do
      it "is successful" do
        expect(call_service).to be_success
      end

      it "creates a server check" do
        expect { call_service }.to change(ServerCheck, :count).by(1)
      end

      it "ties the check to the correct service" do
        expect(call_service.server_check.service).to eq(service)
      end

      it "sets the status" do
        expect(call_service.server_check.status).to eq("up")
      end

      it "sets the response time" do
        expect(call_service.server_check.response_time_ms).to eq(142)
      end

      it "updates last_received_at on the endpoint" do
        expect { call_service }.to change { endpoint.reload.last_received_at }.from(nil)
      end

      it "clears last_error" do
        endpoint.update!(last_error: "previous error")
        call_service
        expect(endpoint.reload.last_error).to be_nil
      end
    end

    context "when the endpoint is not found" do
      it "returns not_found" do
        result = call_service(token: "invalid-token")
        expect(result).not_to be_success
      end

      it "includes not_found error" do
        result = call_service(token: "invalid-token")
        expect(result.errors).to include("not_found")
      end
    end

    context "when the endpoint is inactive" do
      before { endpoint.update!(active: false) }

      it "returns unsuccessful" do
        result = call_service
        expect(result).not_to be_success
      end

      it "includes inactive error" do
        result = call_service
        expect(result.errors).to include("inactive")
      end
    end

    context "when the signature is invalid" do
      it "returns unsuccessful" do
        result = call_service(signature: "bad-signature")
        expect(result).not_to be_success
      end

      it "includes invalid_signature error" do
        result = call_service(signature: "bad-signature")
        expect(result.errors).to include("invalid_signature")
      end
    end

    context "when the body is not valid JSON" do
      it "returns unsuccessful" do
        result = call_service(body: "not-json")
        expect(result).not_to be_success
      end

      it "includes invalid_json error" do
        result = call_service(body: "not-json")
        expect(result.errors).to include("invalid_json")
      end
    end

    context "with a down status" do
      let(:down_payload) do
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
        sig = generate_jwt(endpoint.secret, down_payload.to_json)
        result = call_service(body: down_payload.to_json, signature: sig)
        expect(result.server_check.status).to eq("down")
      end
    end

    context "with a status_change event" do
      let(:change_payload) do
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

      it "creates a server check" do
        sig = generate_jwt(endpoint.secret, change_payload.to_json)
        expect { call_service(body: change_payload.to_json, signature: sig) }.to change(ServerCheck, :count).by(1)
      end

      it "sets the status from new_status" do
        sig = generate_jwt(endpoint.secret, change_payload.to_json)
        result = call_service(body: change_payload.to_json, signature: sig)
        expect(result.server_check.status).to eq("up")
      end
    end

    context "when ServerCheckIngestionService fails" do
      let(:ingestion_service) { instance_double(ServerCheckIngestionService) }

      before do
        allow(ServerCheckIngestionService).to receive(:new).and_return(ingestion_service)
        allow(ingestion_service).to receive(:call).and_return(
          ServerCheckIngestionService::Result.new(success?: false, server_check: nil, errors: [ "validation failed" ])
        )
      end

      it "returns unsuccessful" do
        result = call_service
        expect(result).not_to be_success
      end

      it "records the error on the endpoint" do
        call_service
        expect(endpoint.reload.last_error).to be_present
      end
    end
  end
end
