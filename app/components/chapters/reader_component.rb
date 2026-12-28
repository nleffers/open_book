# The chapter on its own, filling the screen. reader_controller.js opens it, and copies the chapter's text in without its comments.
# On a computer it scrolls down, with black on both sides. On a phone or tablet (pointer-coarse) it's in pages to swipe through.
# A reader gets the copy guard and their watermark here too. It's never printed, so the writer's printer gets the page itself.
class Chapters::ReaderComponent < ApplicationComponent
  def initialize(chapter:, draft:, readership:, previous_chapter:, next_chapter:)
    @chapter = chapter
    @draft = draft
    @readership = readership
    @previous_chapter = previous_chapter
    @next_chapter = next_chapter
  end

  private
    attr_reader :chapter, :draft, :readership, :previous_chapter, :next_chapter

    def path_to(chapter)
      project_draft_chapter_path(draft.project, draft.number, chapter.position)
    end
end
