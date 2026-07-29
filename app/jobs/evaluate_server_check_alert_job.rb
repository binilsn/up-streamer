class EvaluateServerCheckAlertJob < ApplicationJob
  queue_as :default

  def perform(service_id, server_check_id)
    service = Service.find_by(id: service_id)
    server_check = ServerCheck.find_by(id: server_check_id)
    return unless service && server_check

    ServerCheckAlertService.new(service: service, server_check: server_check).call
  end
end
