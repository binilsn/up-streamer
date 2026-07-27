class ServicesController < ApplicationController
  def index
    @services = Service.includes(:webhook_endpoints).all
    @service = Service.new
    @webhook_endpoint = WebhookEndpoint.new
  end

  def create
    @service = Service.new(service_params)
    if @service.save
      redirect_to services_path, notice: "Service created. Token: #{@service.access_token}"
    else
      @services = Service.all
      render :index, status: :unprocessable_entity
    end
  end

  def regenerate_token
    @service = Service.find(params[:id])
    @service.regenerate_access_token
    redirect_to services_path, notice: "Token regenerated for #{@service.name}"
  end

  private

  def service_params
    params.require(:service).permit(:name, :description)
  end

  def webhook_endpoint_url(token)
    host = ENV.fetch("UPSTREAMER_HOST", "http://localhost:3000")
    "#{host}/webhooks/uptimer/#{token}"
  end
  helper_method :webhook_endpoint_url
end
