# Deletes an account and everything that goes with it (#80). It's a job because someone with a lot of chapters could take
# longer than the 30 seconds the proxy waits for a request.
class DeleteAccountJob < ApplicationJob
  def perform(user)
    user.destroy!
  end
end
