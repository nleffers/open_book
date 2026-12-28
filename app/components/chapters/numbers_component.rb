# The draft's chapters that this person can open, by number. "…" stands for the ones left out.
class Chapters::NumbersComponent < ApplicationComponent
  def initialize(chapters:, current:, draft:)
    @chapters = chapters
    @current = current
    @draft = draft
  end

  private
    attr_reader :chapters, :current, :draft

    # The first, the last, and two either side of this one. A group that's false is only "…", unless it's one chapter, which takes no
    # more room than that.
    def groups
      here = chapters.index(current)
      chapters.each_with_index
        .chunk { |_, index| index.in?([ 0, chapters.size - 1 ]) || (index - here).abs <= 2 }
        .map { |shown, group| [ shown || group.one?, group.map(&:first) ] }
    end
end
