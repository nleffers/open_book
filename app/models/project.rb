# A single novel.
class Project < ApplicationRecord
  belongs_to :writer, class_name: "User"
  belongs_to :series, optional: true
  has_many :drafts, -> { order(:number) }, dependent: :destroy
  has_many :readerships, dependent: :destroy
  has_many :uploads, dependent: :destroy

  # The projects this user wrote, and the ones they can read.
  scope :visible_to, ->(user) { where(writer: user).or(where(id: user.reading.select(:id))) }

  validates :title, presence: true
  validates :series_position, numericality: { only_integer: true, greater_than: 0 }, uniqueness: { scope: :series_id }, if: :series
  validate :series_has_the_same_writer, if: :series

  private
    def series_has_the_same_writer
      errors.add(:series, "must belong to the same writer") if series.writer != writer
    end
end
