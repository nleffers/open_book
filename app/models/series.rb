# Connects a writer's projects, such as a novel and its sequels, in order.
class Series < ApplicationRecord
  belongs_to :writer, class_name: "User"
  # Deleting a series keeps its projects.
  has_many :projects, -> { order(:series_position) }, dependent: :nullify

  validates :title, presence: true
end
