# A single novel.
class Project < ApplicationRecord
  belongs_to :writer, class_name: "User"
  belongs_to :series, optional: true
  has_many :drafts, -> { order(:number) }, dependent: :destroy

  validates :title, presence: true
  validates :series_position, numericality: { only_integer: true, greater_than: 0 }, uniqueness: { scope: :series_id }, if: :series
  validate :series_has_the_same_writer, if: :series

  private
    def series_has_the_same_writer
      errors.add(:series, "must belong to the same writer") if series.writer != writer
    end
end
