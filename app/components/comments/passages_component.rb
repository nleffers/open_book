# A chapter's text and the comments on it, for the chapter's own page and Open Mic's, which passes its posting. The writer has no
# readership. A reader gets the copy guard.
class Comments::PassagesComponent < ApplicationComponent
  include ChaptersHelper, CommentsHelper

  def initialize(chapter:, comments:, readership:, posting: nil)
    @chapter = chapter
    @comments = comments
    @readership = readership
    @posting = posting
  end

  private
    attr_reader :chapter, :comments, :readership, :posting

    # Where the writer's page says which comments have been read. The demo's always stay unread.
    def read_comments_path
      project_draft_chapter_read_comments_path(*place_of(chapter)) unless readership || chapter.draft.project.writer.demo?
    end
end
