class HomeController < ApplicationController
  def show
    @writing = Current.user.projects.order(:title)
    @series = Current.user.series.order(:title)
    @reading = Current.user.reading.includes(:writer).order(:title)
  end
end
