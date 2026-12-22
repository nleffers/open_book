# The problems people have reported, newest first.
class Support::TicketsController < Support::BaseController
  before_action :set_ticket, only: %i[ show close ]

  def index
    @tickets = Ticket.order(created_at: :desc).page(params[:page])
  end

  def show
  end

  def close
    @ticket.close!
    redirect_to support_ticket_path(@ticket), notice: "Closed."
  end

  private
    def set_ticket
      @ticket = Ticket.find(params[:id])
    end
end
