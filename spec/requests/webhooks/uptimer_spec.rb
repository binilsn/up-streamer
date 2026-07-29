require "rails_helper"

RSpec.describe "Webhooks", type: :request do
  let!(:service) { create(:service) }
  let!(:endpoint) { create(:webhook_endpoint, service: service, provider: "uptimer") }

  def webhook_payload
    {
      event: "check_result",
      timestamp: "2026-07-27T09:30:00+05:30",
      data: {
        event: "check_result",
        timestamp: "2026-07-27T09:30:00+05:30",
        monitor: { id: 5, name: "API Health", url: "https://api.example.com/health", status: "up" },
        data: {
          status: "up", status_code: 200, response_time: 142,
          checked_at: "2026-07-27T09:30:00+05:30", ssl_valid: true
        }
      }
    }
  end

  def valid_headers
    body = webhook_payload.to_json
    sig = generate_jwt(endpoint.secret, body)
    { "Content-Type" => "application/json", "X-UpTimer-Signature" => sig }
  end

  def post_webhook(provider: "uptimer", token: endpoint.token, body: webhook_payload.to_json, headers: valid_headers)
    post webhooks_receive_path(provider: provider, token: token), params: body, headers: headers
  end

  describe "POST /webhooks/:provider/:token" do
    context "with a valid UpTimer webhook" do
      it "returns 200 OK" do
        post_webhook
        expect(response).to have_http_status(:ok)
      end

      it "creates a server check" do
        expect { post_webhook }.to change(ServerCheck, :count).by(1)
      end

      it "creates the check for the correct service" do
        post_webhook
        expect(ServerCheck.last.service).to eq(service)
      end

      it "enqueues a server check alert job via ingestion service" do
        expect { post_webhook }.to have_enqueued_job(EvaluateServerCheckAlertJob)
      end
    end

    context "with an invalid token" do
      it "returns 404" do
        post_webhook(token: "invalid")
        expect(response).to have_http_status(:not_found)
      end

      it "does not create a server check" do
        expect { post_webhook(token: "invalid") }.not_to change(ServerCheck, :count)
      end
    end

    context "with an invalid signature" do
      it "returns 401" do
        post webhooks_receive_path(provider: "uptimer", token: endpoint.token), params: webhook_payload.to_json,
            headers: { "Content-Type" => "application/json", "X-UpTimer-Signature" => "bad" }
        expect(response).to have_http_status(:unauthorized)
      end

      it "does not create a server check" do
        expect {
          post webhooks_receive_path(provider: "uptimer", token: endpoint.token), params: webhook_payload.to_json,
              headers: { "Content-Type" => "application/json", "X-UpTimer-Signature" => "bad" }
        }.not_to change(ServerCheck, :count)
      end
    end

    context "with an inactive endpoint" do
      before { endpoint.update!(active: false) }

      it "returns 422" do
        post_webhook
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context "with an unknown provider" do
      it "returns 404" do
        post webhooks_receive_path(provider: "unknown", token: endpoint.token), params: webhook_payload.to_json, headers: valid_headers
        expect(response).to have_http_status(:not_found)
      end
    end

    context "with a valid Generic webhook" do
      let!(:generic_endpoint) do
        endpoint.update!(active: false)
        create(:webhook_endpoint, service: service, provider: "generic")
      end

      def generic_headers(endpoint, body)
        sig = OpenSSL::HMAC.hexdigest("SHA256", endpoint.secret, body)
        { "Content-Type" => "application/json", "X-Signature-256" => sig }
      end

      it "returns 200 OK" do
        body = { status: "up", response_time_ms: 142 }.to_json
        post webhooks_receive_path(provider: "generic", token: generic_endpoint.token),
             params: body,
             headers: generic_headers(generic_endpoint, body)
        expect(response).to have_http_status(:ok)
      end

      it "creates a server check" do
        body = { status: "up", response_time_ms: 142 }.to_json
        expect {
          post webhooks_receive_path(provider: "generic", token: generic_endpoint.token),
               params: body,
               headers: generic_headers(generic_endpoint, body)
        }.to change(ServerCheck, :count).by(1)
      end
    end

    context "with a provider mismatch" do
      let!(:uptimer_endpoint) do
        endpoint.update!(active: false)
        create(:webhook_endpoint, service: service, provider: "uptimer")
      end

      it "returns 404 when provider in URL doesn't match endpoint" do
        post webhooks_receive_path(provider: "generic", token: uptimer_endpoint.token),
             params: webhook_payload.to_json,
             headers: valid_headers
        expect(response).to have_http_status(:not_found)
      end
    end

    context "with a builtin provider" do
      it "returns 422" do
        post webhooks_receive_path(provider: "builtin", token: endpoint.token),
             params: webhook_payload.to_json,
             headers: valid_headers
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "returns a helpful error message" do
        post webhooks_receive_path(provider: "builtin", token: endpoint.token),
             params: webhook_payload.to_json,
             headers: valid_headers
        expect(JSON.parse(response.body)["errors"]).to include(/builtin endpoints don't accept webhooks/i)
      end
    end
  end
end
