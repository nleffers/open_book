class Comment < ApplicationRecord
  # Overlapping passages stack their highlights, so each one makes the words darker. This keeps it to three shades.
  MAX_OVERLAPPING_PASSAGES = 3

  belongs_to :chapter
  belongs_to :readership, optional: true
  has_many :votes, dependent: :delete_all

  validates :body, presence: true
  validates :start_offset, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :end_offset, numericality: { only_integer: true, greater_than: :start_offset }
  validate :not_too_many_overlapping_passages, on: :create, if: -> { chapter && errors.none? }

  after_create_commit do
    broadcast_append_later_to chapter, :writer, target: "comments", locals: { for_writer: true }
    broadcast_append_later_to chapter, :readers, target: "comments", locals: { for_writer: false }
    broadcast_append_later_to chapter, :open_mic, target: "comments", locals: { for_writer: false, posting: chapter.posting } if chapter.posting
  end

  # Sends the writer's page the comment's new votes. Every copy of the comment on the page has the class, so the open box
  # updates too.
  def broadcast_votes
    broadcast_update_later_to chapter, :writer, targets: ".#{ActionView::RecordIdentifier.dom_id(self, :votes)}", partial: "comments/votes"
  end

  private
    # A comment on exactly the same words as another joins its passage, so it never adds a shade.
    def not_too_many_overlapping_passages
      passages = chapter.comments.where(start_offset: ...end_offset, end_offset: (start_offset + 1)..)
        .distinct.pluck(:start_offset, :end_offset)
      return if passages.include?([ start_offset, end_offset ])

      errors.add(:base, "Too many comments overlap here") if most_overlapping(passages << [ start_offset, end_offset ]) > MAX_OVERLAPPING_PASSAGES
    end

    # Walks along the text, counting passages as they start and end. A passage ending where another starts doesn't overlap it.
    def most_overlapping(passages)
      passages.flat_map { |from, to| [ [ from, 1 ], [ to, -1 ] ] }.sort
        .reduce([ 0, 0 ]) { |(now, most), (_, change)| [ now + change, [ most, now + change ].max ] }.last
    end
end
