# The problems people have reported, newest first.
class Support::TicketsController < Support::BaseController
  def index
    @tickets = Ticket.order(created_at: :desc).page(params[:page])
  end

  def show
    @ticket = Ticket.find(params[:id])
  end
end
