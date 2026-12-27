# Only the writer sees these pages. A project's page shows its readers the other books in the series that they can read.
class SeriesController < ApplicationController
  before_action :set_series, only: %i[ show edit update destroy ]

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
    @books = @series.projects.to_a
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

  def destroy
    @series.destroy!
    redirect_to root_path, notice: "Deleted #{@series.title}.", status: :see_other
  end

  private
    def set_series
      @series = Current.user.series.find(params[:id])
    end

    def series_params
      params.expect(series: [ :title ])
    end
end
