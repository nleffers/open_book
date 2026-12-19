# The writer adds and removes readers here. Nobody else can reach it.
class ReadershipsController < ApplicationController
  before_action :set_project
  # Adding a reader shows whether an email address has an account, as sign-up does, so it has the same limit.
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to project_path(params[:project_id]), alert: "Try again later." }

  def create
    user = User.find_by(email_address: params.expect(readership: [ :email_address ])[:email_address])
    return redirect_to @project, alert: "No account has that email address." unless user

    readership = @project.readerships.build(user: user)
    if readership.save
      redirect_to @project, notice: "Added #{user.email_address} as #{readership.pseudonym}."
    else
      redirect_to @project, alert: "#{readership.errors.full_messages.to_sentence}."
    end
  end

  def destroy
    readership = @project.readerships.current.find(params[:id])
    readership.remove!
    redirect_to @project, notice: "Removed #{readership.user.email_address}.", status: :see_other
  end

  private
    def set_project
      @project = Current.user.projects.find(params[:project_id])
    end
end
