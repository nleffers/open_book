# Ends the live updates of every page someone has open. Pages that are still signed in connect again by themselves.
class DisconnectJob < ApplicationJob
  def perform(user)
    ActionCable.server.remote_connections.where(current_user: user).disconnect
  end
end
