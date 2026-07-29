class Webhooks::WebhooksController < ActionController::API
  wrap_parameters false

  rescue_from ActionController::BadRequest, with: :bad_request

  def receive
    if params[:provider] == "builtin"
      return render json: { errors: [ "builtin endpoints don't accept webhooks — health checks are performed automatically" ] },
                    status: :unprocessable_entity
    end

    adapter = adapter_for(params[:provider])
    return head(:not_found) unless adapter

    endpoint = WebhookEndpoint.includes(:service).find_by(token: params[:token], provider: params[:provider])
    return head(:not_found) unless endpoint
    return render json: { errors: [ "inactive" ] }, status: :unprocessable_content unless endpoint.active?

    unless adapter.verify_signature(endpoint.secret)
      endpoint.update!(last_error: "Signature verification failed")
      return head(:unauthorized)
    end

    result = adapter.call
    unless result.success?
      return render json: { errors: result.errors }, status: :unprocessable_content
    end

    check_result = ServerCheckIngestionService.new(
      token: endpoint.service.access_token,
      params: result.params
    ).call

    if check_result.success?
      endpoint.update!(last_received_at: Time.current, last_error: nil)

      head :ok
    else
      endpoint.update!(last_error: check_result.errors&.join(", "))
      render json: { errors: check_result.errors }, status: :unprocessable_content
    end
  end

  private

  def adapter_for(provider)
    case provider
    when "uptimer"
      Webhooks::Adapters::UptimerAdapter.new(raw_body: request.raw_post, headers: request.headers)
    when "generic"
      Webhooks::Adapters::GenericAdapter.new(raw_body: request.raw_post, headers: request.headers)
    when "builtin"
      nil # handled below
    else
      nil
    end
  end

  def bad_request
    render json: { errors: [ "invalid_json" ] }, status: :unprocessable_entity
  end
end
