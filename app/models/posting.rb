# A chapter the writer has shared on Open Mic, where anyone signed in can read it and comment on it. Its created_at is
# when it went on Open Mic. Taking it off deletes it, and the chapter's comments stay.
class Posting < ApplicationRecord
  belongs_to :chapter

  validates :chapter_id, uniqueness: true
  normalizes :title, with: ->(title) { title.strip.presence }

  # Everyone's, except those from hidden projects, and projects this user is banned from.
  scope :visible_to, ->(user) {
    where(chapter: Chapter.where(draft: Draft.where(project: Project.not_hidden.where.not(id: user.projects_banned_from))))
  }

  def project
    chapter.draft.project
  end

  # The writer's pen name, if they chose to show it.
  def byline
    show_pen_name ? project.writer.pen_name_or_name : "Anonymous"
  end

  # Who this user comments and votes as: their reader record on the project, or a new one from Open Mic, with a new
  # pseudonym. The writer has none.
  def readership_for(user)
    return if project.writer == user

    project.readerships.current.find_by(user:) || project.readerships.create!(user:, open_mic: true)
  end
end
