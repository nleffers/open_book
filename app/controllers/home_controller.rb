class HomeController < ApplicationController
  def show
    @writing = Current.user.projects.order(:title)
    @series = Current.user.series.order(:title)
    @reading = Current.user.reading.order(:title)
  end
end
