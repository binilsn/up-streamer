class WebhookEndpointsController < ApplicationController
  before_action :set_service
  before_action :set_endpoint, only: [ :edit, :update, :destroy ]

  # POST /services/:service_id/webhook_endpoints
  def create
    @endpoint = @service.webhook_endpoints.create(provider: endpoint_params[:provider])
    if @endpoint.persisted?
      notice = "Webhook endpoint created for #{@service.name}. " \
               "Configure this URL in #{provider_label(@endpoint.provider)}: #{webhook_url(@endpoint)}"
      redirect_to services_path, notice: notice
    else
      redirect_to services_path, alert: "Failed to create webhook endpoint: #{@endpoint.errors.full_messages.join(', ')}"
    end
  end

  # GET /services/:service_id/webhook_endpoints/:id/edit
  def edit
  end

  # PATCH /services/:service_id/webhook_endpoints/:id
  def update
    if @endpoint.update(endpoint_params)
      redirect_to services_path, notice: "Webhook endpoint updated for #{@service.name}"
    else
      render :edit, status: :unprocessable_content
    end
  end

  # DELETE /services/:service_id/webhook_endpoints/:id
  def destroy
    @endpoint.destroy!
    redirect_to services_path, notice: "Webhook endpoint deleted for #{@service.name}"
  end

  private

  def set_service
    @service = Service.find(params[:service_id])
  end

  def set_endpoint
    @endpoint = @service.webhook_endpoints.find(params[:id])
  end

  def endpoint_params
    params.require(:webhook_endpoint).permit(:provider, :secret, :monitor_id, :monitor_name, :active)
  end

  def webhook_url(endpoint)
    "#{request.base_url}/webhooks/#{endpoint.provider}/#{endpoint.token}"
  end
  helper_method :webhook_url

  def provider_label(provider)
    case provider
    when "uptimer" then "UpTimer"
    when "generic" then "Generic Webhook"
    when "builtin" then "Builtin (auto)"
    else provider
    end
  end
  helper_method :provider_label
end
