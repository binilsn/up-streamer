class Webhooks::UptimerController < ActionController::API
  # UpTimer sends webhook POSTs with server check results.
  # Each endpoint has a unique token embedded in the URL that identifies the service.
  wrap_parameters false

  rescue_from ActionController::BadRequest, with: :bad_request

  def receive
    result = Webhooks::UptimerService.new(
      token: params[:token],
      raw_body: request.raw_post,
      signature_header: request.headers["X-UpTimer-Signature"]
    ).call

    if result.success?
      head :ok
    else
      status = case result.errors
               when [ "not_found" ] then :not_found
               when [ "invalid_signature" ] then :unauthorized
               else :unprocessable_content
               end
      render json: { errors: result.errors }, status: status
    end
  end

  private

  def bad_request
    render json: { errors: [ "invalid_json" ] }, status: :unprocessable_entity
  end
end
