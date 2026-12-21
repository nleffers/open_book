# A reader agreeing (agree: true) or disagreeing with a comment. Taking it back deletes the record.
# Only the writer sees votes: they're never on readers' pages or in their broadcasts.
class Vote < ApplicationRecord
  belongs_to :comment
  belongs_to :readership

  validates :agree, inclusion: { in: [ true, false ] }
  validate :not_on_own_comment

  after_commit { comment.broadcast_votes }

  private
    def not_on_own_comment
      errors.add(:base, "You can't vote on your own comment") if comment && readership_id == comment.readership_id
    end
end
