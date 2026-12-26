# Ends the live updates of someone who's been banned from the app.
class DisconnectJob < ApplicationJob
  def perform(user)
    ActionCable.server.remote_connections.where(current_user: user).disconnect
  end
end
