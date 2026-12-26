# One person reporting a comment to the moderators. It keeps what the comment said then, since the commenter can edit it.
class Report < ApplicationRecord
  belongs_to :reported_comment, touch: true
  belongs_to :reporter, class_name: "User", optional: true

  normalizes :note, with: ->(note) { note.strip.presence }

  validates :body, presence: true
end
