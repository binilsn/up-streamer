module ApplicationHelper
  include Pagy::Frontend

  def webhook_url(endpoint)
    "#{request.base_url}/webhooks/#{endpoint.provider}/#{endpoint.token}"
  end

  def provider_badge_class(provider)
    case provider
    when "uptimer" then "bg-purple-100 text-purple-700"
    when "generic" then "bg-blue-100 text-blue-700"
    when "builtin" then "bg-green-100 text-green-700"
    else "bg-surface-container text-on-surface-variant"
    end
  end
end
