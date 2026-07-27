class WebhookEndpointsController < ApplicationController
  before_action :set_service

  # POST /services/:service_id/webhook_endpoints
  def create
    @endpoint = @service.webhook_endpoints.create!
    notice = "Webhook endpoint created for #{@service.name}. " \
             "Configure this URL in UpTimer: #{webhook_url(@endpoint.token)}"
    redirect_to services_path, notice: notice
  end

  # PATCH /services/:service_id/webhook_endpoints/:id
  def update
    @endpoint = @service.webhook_endpoints.find(params[:id])
    if @endpoint.update(endpoint_params)
      redirect_to services_path, notice: "Webhook endpoint updated for #{@service.name}"
    else
      redirect_to services_path, alert: "Failed to update webhook endpoint"
    end
  end

  # DELETE /services/:service_id/webhook_endpoints/:id
  def destroy
    @endpoint = @service.webhook_endpoints.find(params[:id])
    @endpoint.destroy!
    redirect_to services_path, notice: "Webhook endpoint deleted for #{@service.name}"
  end

  private

  def set_service
    @service = Service.find(params[:service_id])
  end

  def endpoint_params
    params.require(:webhook_endpoint).permit(:secret, :monitor_id, :monitor_name, :active)
  end

  def webhook_url(token)
    host = ENV.fetch("UPSTREAMER_HOST", "http://localhost:3000")
    "#{host}/webhooks/uptimer/#{token}"
  end
end
