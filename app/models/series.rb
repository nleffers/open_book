# Connects a writer's projects, such as a novel and its sequels, in order.
class Series < ApplicationRecord
  belongs_to :writer, class_name: "User"
  # Deleting a series keeps its projects.
  has_many :projects, -> { order(:series_position) }, dependent: :nullify

  validates :title, presence: true

  def move_up(project)
    swap(project, projects.where(series_position: ...project.series_position).last)
  end

  def move_down(project)
    swap(project, projects.where(series_position: (project.series_position + 1)..).first)
  end

  private
    # Two books can't have the same place, even for a moment, so one gives up its place first.
    def swap(project, other)
      return unless other

      transaction do
        place, other_place = project.series_position, other.series_position
        project.update_columns(series_position: nil)
        other.update!(series_position: place)
        project.update!(series_position: other_place)
      end
    end
end
