# Only the writer sees their series, for now. Readers will see the books they have access to (#20).
class SeriesController < ApplicationController
  before_action :set_series, only: %i[ show edit update move ]

  def new
    @series = Current.user.series.new
  end

  def create
    @series = Current.user.series.new(series_params)

    if @series.save
      redirect_to @series, notice: "Series created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def show
  end

  def edit
  end

  def update
    if @series.update(series_params)
      redirect_to @series, notice: "Series saved."
    else
      render :edit, status: :unprocessable_content
    end
  end

  # Moves one of its books up or down a place.
  def move
    book = @series.projects.find(params[:project_id])
    params[:direction] == "up" ? @series.move_up(book) : @series.move_down(book)
    redirect_to @series
  end

  private
    def set_series
      @series = Current.user.series.find(params[:id])
    end

    def series_params
      params.expect(series: [ :title ])
    end
end
