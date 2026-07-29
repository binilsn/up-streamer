require "rails_helper"

RSpec.describe BuiltinCheckService do
  subject(:checker) { described_class.new(endpoint: endpoint) }

  let!(:service) { create(:service, url: "https://api.example.com/health") }
  let!(:endpoint) { create(:webhook_endpoint, :builtin, service: service) }
  let(:http_response) { Net::HTTPOK.new(1.0, "200", "OK") }
  let(:http) { instance_double(Net::HTTP) }


  before do
    allow(http_response).to receive(:body).and_return("ok")
    allow(Net::HTTP).to receive(:new).and_return(http)
    allow(http).to receive(:open_timeout=)
    allow(http).to receive(:read_timeout=)
    allow(http).to receive(:use_ssl=)
    allow(http).to receive(:verify_mode=)
    allow(http).to receive(:request).and_return(http_response)
  end

  describe "#call" do
    context "when the service responds with 200" do
      it "returns a successful result" do
        result = checker.call
        expect(result.success?).to be true
      end

      it "creates a server check" do
        expect { checker.call }.to change(ServerCheck, :count).by(1)
      end

      it "sets the status to up" do
        result = checker.call
        expect(result.server_check.status).to eq("up")
      end

      it "includes source: builtin in metadata" do
        result = checker.call
        expect(result.server_check.metadata["source"]).to eq("builtin")
      end

      it "updates last_received_at on the endpoint" do
        expect { checker.call }.to change { endpoint.reload.last_received_at }
      end
    end

    context "when the service returns 500" do
      let(:http_response) { Net::HTTPInternalServerError.new(1.0, "500", "Internal Server Error") }

      it "sets the status to degraded" do
        result = checker.call
        expect(result.server_check.status).to eq("degraded")
      end
    end

    context "when the service is unreachable" do
      before do
        allow(http).to receive(:request).and_raise(Errno::ECONNREFUSED)
      end

      it "returns a result" do
        result = checker.call
        expect(result.success?).to be true
      end

      it "creates a server check with down status" do
        result = checker.call
        expect(result.server_check.status).to eq("down")
      end

      it "records the error on the endpoint" do
        checker.call
        expect(endpoint.reload.last_error).to be_present
      end
    end

    context "when the service times out" do
      before do
        allow(http).to receive(:request).and_raise(Net::OpenTimeout)
      end

      it "creates a server check with down status" do
        result = checker.call
        expect(result.server_check.status).to eq("down")
      end
    end

    context "when the service has no URL" do
      let!(:service) { create(:service, url: nil) }

      it "returns an unsuccessful result" do
        result = checker.call
        expect(result.success?).to be false
      end

      it "does not create a server check" do
        expect { checker.call }.not_to change(ServerCheck, :count)
      end
    end

    context "when the URL host cannot be resolved" do
      before do
        allow(http).to receive(:request).and_raise(SocketError, "getaddrinfo: Name or service not known")
      end

      it "creates a server check with down status" do
        result = checker.call
        expect(result.server_check.status).to eq("down")
      end
    end
  end
end
