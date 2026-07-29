require "rails_helper"

RSpec.describe ServerCheckAlertService do
  let!(:service) { create(:service) }

  describe "#call" do
    context "with a down server check" do
      let!(:server_check) { create(:server_check, service: service, status: "down") }

      it "creates an alert" do
        expect {
          described_class.new(service: service, server_check: server_check).call
        }.to change(Alert, :count).by(1)
      end

      it "creates a server_check source alert" do
        described_class.new(service: service, server_check: server_check).call
        expect(Alert.last.source).to eq("server_check")
      end

      it "sets severity to critical for down status" do
        described_class.new(service: service, server_check: server_check).call
        expect(Alert.last.severity).to eq("critical")
      end

      it "sets the title to include service name and status" do
        described_class.new(service: service, server_check: server_check).call
        expect(Alert.last.title).to include(service.name, "DOWN")
      end
    end

    context "with a degraded server check" do
      let!(:server_check) { create(:server_check, service: service, status: "degraded") }

      it "creates an alert" do
        expect {
          described_class.new(service: service, server_check: server_check).call
        }.to change(Alert, :count).by(1)
      end

      it "sets severity to high for degraded status" do
        described_class.new(service: service, server_check: server_check).call
        expect(Alert.last.severity).to eq("high")
      end
    end

    context "with an up server check" do
      let!(:server_check) { create(:server_check, service: service, status: "up") }

      context "when there are no existing alerts" do
        it "does not create an alert" do
          expect {
            described_class.new(service: service, server_check: server_check).call
          }.not_to change(Alert, :count)
        end
      end

      context "when there are existing unresolved alerts" do
        let!(:existing_alert) do
          Alert.create!(
            service: service,
            source: "server_check",
            title: "#{service.name} is DOWN",
            description: "Server is down",
            severity: "critical",
            status: "active",
            triggered_at: 5.minutes.ago
          )
        end

        it "resolves existing alerts" do
          described_class.new(service: service, server_check: server_check).call
          expect(existing_alert.reload.status).to eq("resolved")
        end

        it "sets resolved_at" do
          described_class.new(service: service, server_check: server_check).call
          expect(existing_alert.reload.resolved_at).to be_present
        end
      end
    end

    context "with multiple consecutive down checks" do
      let!(:first_check) { create(:server_check, service: service, status: "down") }

      it "creates only one alert for repeated failures" do
        described_class.new(service: service, server_check: first_check).call
        expect {
          second_check = create(:server_check, service: service, status: "down")
          described_class.new(service: service, server_check: second_check).call
        }.not_to change(Alert, :count)
      end

      it "updates the metadata of the existing alert" do
        described_class.new(service: service, server_check: first_check).call
        alert = Alert.last
        original_check_id = alert.metadata["server_check_id"]
        second_check = create(:server_check, service: service, status: "down")
        described_class.new(service: service, server_check: second_check).call
        expect(alert.reload.metadata["server_check_id"]).not_to eq(original_check_id)
      end
    end

    context "with a different service" do
      let!(:service_b) { create(:service) }
      let!(:server_check_a) { create(:server_check, service: service, status: "down") }

      it "creates an alert only for the affected service" do
        described_class.new(service: service, server_check: server_check_a).call
        expect(Alert.count).to eq(1)
        expect(Alert.last.service).to eq(service)
      end
    end
  end
end
