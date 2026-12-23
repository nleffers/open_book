# Support closing a ticket it's done with.
class Support::ClosuresController < Support::BaseController
  def create
    ticket = Ticket.find(params[:ticket_id])
    ticket.close!
    redirect_to support_ticket_path(ticket), notice: "Closed."
  end
end
