require "rails_helper"

RSpec.describe "Webhooks::Uptimer", type: :request do
  let!(:service) { create(:service) }
  let!(:endpoint) { create(:webhook_endpoint, service: service) }
  let(:token) { endpoint.token }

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
  let(:signature) { generate_jwt(endpoint.secret, raw_body) }

  let(:headers) do
    {
      "Content-Type" => "application/json",
      "X-UpTimer-Signature" => signature
    }
  end

  describe "POST /webhooks/uptimer/:token" do
    context "with a valid webhook" do
      it "returns 200 OK" do
        post webhooks_uptimer_path(token: token), params: raw_body, headers: headers
        expect(response).to have_http_status(:ok)
      end

      it "creates a server check" do
        expect {
          post webhooks_uptimer_path(token: token), params: raw_body, headers: headers
        }.to change(ServerCheck, :count).by(1)
      end

      it "creates the check for the correct service" do
        post webhooks_uptimer_path(token: token), params: raw_body, headers: headers
        expect(ServerCheck.last.service).to eq(service)
      end
    end

    context "with an invalid token" do
      it "returns 404" do
        post webhooks_uptimer_path(token: "invalid"), params: raw_body, headers: headers
        expect(response).to have_http_status(:not_found)
      end

      it "does not create a server check" do
        expect {
          post webhooks_uptimer_path(token: "invalid"), params: raw_body, headers: headers
        }.not_to change(ServerCheck, :count)
      end
    end

    context "with an invalid signature" do
      let(:bad_headers) do
        {
          "Content-Type" => "application/json",
          "X-UpTimer-Signature" => "bad-signature"
        }
      end

      it "returns 401" do
        post webhooks_uptimer_path(token: token), params: raw_body, headers: bad_headers
        expect(response).to have_http_status(:unauthorized)
      end

      it "does not create a server check" do
        expect {
          post webhooks_uptimer_path(token: token), params: raw_body, headers: bad_headers
        }.not_to change(ServerCheck, :count)
      end
    end

    context "with an inactive endpoint" do
      before { endpoint.update!(active: false) }

      it "returns 422" do
        post webhooks_uptimer_path(token: token), params: raw_body, headers: headers
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    # Malformed JSON is handled by Rails' built-in JSON parser middleware
    # which returns 400 before reaching the controller — tested in service spec
  end
end
