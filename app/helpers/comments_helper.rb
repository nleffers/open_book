# Where a comment's buttons and links go. On Open Mic that's by its posting, so they come back to that page. Otherwise it's by its
# chapter.
module CommentsHelper
  def comments_path_for(chapter, posting)
    posting ? posting_comments_path(posting) : project_draft_chapter_comments_path(*place_of(chapter))
  end

  def comment_path_for(comment, posting)
    posting ? posting_comment_path(posting, comment) : project_draft_chapter_comment_path(*place_of(comment.chapter), comment)
  end

  def vote_path_for(comment, posting)
    posting ? posting_comment_vote_path(posting, comment) : project_draft_chapter_comment_vote_path(*place_of(comment.chapter), comment)
  end

  def report_path_for(comment, posting)
    posting ? new_posting_comment_report_path(posting, comment) : new_project_draft_chapter_comment_report_path(*place_of(comment.chapter), comment)
  end

  # The page it's on, with its box open. See openLinkedComment in passage_controller.js.
  def comment_page_path_for(comment, posting)
    anchor = dom_id(comment)
    posting ? posting_path(posting, anchor:) : project_draft_chapter_path(*place_of(comment.chapter), anchor:)
  end

  private
    def place_of(chapter)
      [ chapter.draft.project, chapter.draft.number, chapter.position ]
    end
end
