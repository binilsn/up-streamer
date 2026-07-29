require "rails_helper"

RSpec.describe PerformBuiltinChecksJob do
  let!(:service) { create(:service, url: "https://api.example.com/health") }
  let!(:endpoint) { create(:webhook_endpoint, :builtin, service: service) }

  describe "#perform" do
    context "with active builtin endpoints" do
      before do
        allow_any_instance_of(BuiltinCheckService).to receive(:call).and_return(
          BuiltinCheckService::Result.new(success?: true, server_check: nil, error: nil)
        )
      end

      it "calls BuiltinCheckService for each endpoint" do
        expect_any_instance_of(BuiltinCheckService).to receive(:call).once
        described_class.new.perform
      end
    end

    context "with no builtin endpoints" do
      let!(:endpoint) { create(:webhook_endpoint, :generic, service: service) }

      it "does not call BuiltinCheckService" do
        expect(BuiltinCheckService).not_to receive(:new)
        described_class.new.perform
      end
    end

    context "with an inactive builtin endpoint" do
      let!(:endpoint) { create(:webhook_endpoint, :builtin, service: service, active: false) }

      it "does not call BuiltinCheckService" do
        expect(BuiltinCheckService).not_to receive(:new)
        described_class.new.perform
      end
    end

    context "when BuiltinCheckService raises an error" do
      before do
        allow_any_instance_of(BuiltinCheckService).to receive(:call).and_raise(StandardError.new("test error"))
      end

      it "does not propagate the error" do
        expect { described_class.new.perform }.not_to raise_error
      end
    end

    context "with multiple builtin endpoints" do
      let!(:service2) { create(:service, url: "https://auth.example.com/health") }
      let!(:endpoint2) { create(:webhook_endpoint, :builtin, service: service2) }

      before do
        allow_any_instance_of(BuiltinCheckService).to receive(:call).and_return(
          BuiltinCheckService::Result.new(success?: true, server_check: nil, error: nil)
        )
      end

      it "checks all endpoints" do
        expect(BuiltinCheckService).to receive(:new).twice.and_call_original
        described_class.new.perform
      end
    end
  end
end
