# What a reader or the writer (no readership) says about a passage. Only they can edit it, and only they
# or a moderator can delete it. A deleted comment is a note with nothing in it, so the ones around it still make sense.
class Comment < ApplicationRecord
  # Overlapping passages stack their highlights, so each one makes the words darker. This keeps it to three shades.
  MAX_OVERLAPPING_PASSAGES = 3

  belongs_to :chapter
  belongs_to :readership, optional: true
  has_one :draft, through: :chapter
  has_many :votes, dependent: :delete_all
  # If it's been reported, the moderators keep a copy of what it said.
  has_one :reported_comment, dependent: :nullify

  scope :undeleted, -> { where(deleted_at: nil) }
  scope :from_readers, -> { undeleted.where.not(readership_id: nil) }
  # The writer hasn't seen these: not on the draft's comments page, and not by opening their highlight. The writer's own
  # never count.
  scope :unread, -> { from_readers.where(read_at: nil) }

  validates :body, presence: true, unless: :deleted?
  validates :start_offset, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :end_offset, numericality: { only_integer: true, greater_than: :start_offset }
  validate :not_too_many_overlapping_passages, on: :create, if: -> { chapter && errors.none? }

  after_create_commit do
    broadcast_append_later_to chapter, :writer, target: "comments", renderable: live_component(for_writer: true)
    broadcast_append_later_to chapter, :readers, target: "comments", renderable: live_component(for_writer: false)
    broadcast_append_later_to chapter, :open_mic, target: "comments", renderable: live_component(for_writer: false, posting: chapter.posting) if chapter.posting
  end

  after_create_commit :tell_the_writer, if: :readership

  # Every copy of the comment on a page has these classes, so the open box updates too.
  after_update_commit do
    audiences.each do |audience|
      if deleted?
        broadcast_update_later_to chapter, audience, targets: class_for(:content), renderable: Comments::DeletedComponent.render_later(comment: self)
      else
        broadcast_update_later_to chapter, audience, targets: class_for(:body), renderable: Comments::BodyComponent.render_later(comment: self)
      end
    end
  end

  # When the whole chapter is going, there's no page left to update.
  after_destroy_commit unless: :destroyed_by_association do
    audiences.each { |audience| broadcast_remove_to chapter, audience, targets: class_for }
  end

  # Nil if their account has been deleted.
  def commenter
    readership ? readership.user : draft.project.writer
  end

  # As readers see it.
  def commenter_name
    readership&.pseudonym || "Author"
  end

  # Nil if they haven't voted, or they're the writer, who can't.
  def vote_by(readership)
    votes.find { |vote| vote.readership_id == readership.id } if readership
  end

  def deleted?
    deleted_at?
  end

  def unread?
    readership_id? && !deleted? && !read_at?
  end

  def edited?
    !deleted? && updated_at != created_at
  end

  # Erases it and leaves a note. Once there are only notes on a passage, they go too, and so does its highlight.
  def remove!(by_moderator: false)
    transaction do
      votes.delete_all
      update!(body: "", deleted_at: Time.current, deleted_by_moderator: by_moderator)
    end

    passage = chapter.comments.where(start_offset:, end_offset:).to_a
    passage.each(&:destroy!) if passage.all?(&:deleted?)
    draft.project.writer.update_bell if readership
  end

  # Sends the writer's page the comment's new votes.
  def broadcast_votes
    broadcast_update_later_to chapter, :writer, targets: class_for(:votes), renderable: Comments::VotesComponent.render_later(comment: self)
  end

  private
    # The bell shows it at once. The email is only for the first unread one on the draft, and there isn't another until the
    # writer has read them all.
    def tell_the_writer
      draft.project.writer.update_bell
      NotificationsMailer.unread_comments(draft).deliver_later if draft.comments.unread.minimum(:id) == id
    end

    # For a live update, which is rendered later, in a job.
    def live_component(**)
      Comments::CommentComponent.render_later(comment: self, live: true, **)
    end

    # The pages the comment is on.
    def audiences
      [ :writer, :readers, (:open_mic if chapter.posting) ].compact
    end

    def class_for(part = nil)
      ".#{ActionView::RecordIdentifier.dom_id(self, part)}"
    end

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
