require "rails_helper"

RSpec.describe PerformBuiltinChecksJob do
  let(:service) { create(:service, url: "https://api.example.com/health") }
  let!(:endpoint) { create(:webhook_endpoint, :builtin, service: service) }

  describe "#perform" do
    context "with active builtin endpoints" do
      before do
        relation = [ endpoint ]
        def relation.find_each(&block)
          each(&block)
        end
        scope = double("builtin_scope")
        allow(scope).to receive(:active).and_return(relation)
        allow(WebhookEndpoint).to receive(:builtin).and_return(scope)
        allow(BuiltinCheckService).to receive(:new).and_return(
          instance_double(BuiltinCheckService, call: BuiltinCheckService::Result.new(success?: true, server_check: nil, error: nil))
        )
      end

      it "calls BuiltinCheckService" do
        described_class.new.perform
        expect(BuiltinCheckService).to have_received(:new).with(endpoint: endpoint)
      end
    end

    context "with no builtin endpoints" do
      before do
        empty_relation = []
        def empty_relation.find_each(&block)
          each(&block)
        end
        scope = double("builtin_scope")
        allow(scope).to receive(:active).and_return(empty_relation)
        allow(WebhookEndpoint).to receive(:builtin).and_return(scope)
        allow(BuiltinCheckService).to receive(:new)
      end

      it "does not call BuiltinCheckService" do
        described_class.new.perform
        expect(BuiltinCheckService).not_to have_received(:new)
      end
    end

    context "when BuiltinCheckService raises an error" do
      let(:checker) { instance_double(BuiltinCheckService) }

      before do
        relation = [ endpoint ]
        def relation.find_each(&block)
          each(&block)
        end
        scope = double("builtin_scope")
        allow(scope).to receive(:active).and_return(relation)
        allow(WebhookEndpoint).to receive(:builtin).and_return(scope)
        allow(BuiltinCheckService).to receive(:new).and_return(checker)
        allow(checker).to receive(:call).and_raise(StandardError, "test error")
      end

      it "does not propagate the error" do
        expect { described_class.new.perform }.not_to raise_error
      end
    end
  end
end
