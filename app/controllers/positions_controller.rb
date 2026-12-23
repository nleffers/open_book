# The writer moving one of a series' books up or down a place.
class PositionsController < ApplicationController
  def update
    series = Current.user.series.find(params[:series_id])
    book = series.projects.find(params[:project_id])
    params[:direction] == "up" ? series.move_up(book) : series.move_down(book)
    redirect_to series
  end
end
