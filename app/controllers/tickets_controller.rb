# Reporting a problem to support. Anyone can, and someone who isn't signed in gives an email address to be answered at.
class TicketsController < ApplicationController
  allow_unauthenticated_access
  # It's open to anyone, so nobody can fill the list with a flood of them.
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_ticket_path, alert: "Try again later." }

  def new
    @ticket = Ticket.new
  end

  def create
    @ticket = Ticket.new(params.expect(ticket: [ :body, :email_address ]))
    @ticket.user = Current.user if authenticated?

    if @ticket.save
      redirect_to new_ticket_path, notice: "Thanks. Support will look into it and answer at #{@ticket.email_address}."
    else
      render :new, status: :unprocessable_content
    end
  end
end
