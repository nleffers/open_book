class HomeController < ApplicationController
  def show
    @writing = Current.user.projects.order(:title)
    @reading = Current.user.reading.order(:title)
  end
end
