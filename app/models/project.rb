# A single novel.
class Project < ApplicationRecord
  belongs_to :writer, class_name: "User"
  belongs_to :series, optional: true
  has_many :drafts, -> { order(:number) }, dependent: :destroy
  has_many :readerships, dependent: :destroy
  has_many :bans, through: :readerships
  has_many :invitations, dependent: :destroy
  # The people reading it now, by invite.
  has_many :reading_users, -> { merge(Readership.invited) }, through: :readerships, source: :user
  has_many :uploads, dependent: :destroy
  has_many :reported_comments, dependent: :nullify

  # The projects this user wrote, and the ones they can read.
  scope :visible_to, ->(user) { where(writer: user).or(where(id: user.reading.select(:id))) }

  # Nobody sees the projects of a writer who's banned from the app.
  scope :not_hidden, -> { where.not(writer: User.banned) }

  before_validation :go_to_the_end_of_the_series, if: -> { series_id_changed? && !series_position_changed? }

  validates :title, presence: true
  validates :series_position, numericality: { only_integer: true, greater_than: 0 }, uniqueness: { scope: :series_id }, if: :series
  validate :series_has_the_same_writer, if: :series

  private
    def go_to_the_end_of_the_series
      self.series_position = series && series.projects.maximum(:series_position).to_i + 1
    end

    def series_has_the_same_writer
      errors.add(:series, "must belong to the same writer") if series.writer != writer
    end
end
