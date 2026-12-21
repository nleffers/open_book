# A reader agreeing (agree: true) or disagreeing with a comment. Taking it back deletes the record.
# Only the writer sees votes: they're never on readers' pages or in their broadcasts.
class Vote < ApplicationRecord
  belongs_to :comment
  belongs_to :readership

  validates :agree, inclusion: { in: [ true, false ] }

  after_commit { comment.broadcast_votes }
end
