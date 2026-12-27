module ChaptersHelper
  # It's cleaned when it's saved too. Doing it again here means the page is safe by itself.
  def manuscript_html(html)
    sanitize(html, scrubber: ManuscriptHtml::Scrubber.new)
  end

  # The chapters to show as numbers, in groups: the first, the last, and two either side of this one. A group that's false is only "…",
  # unless it's one chapter, which takes no more room than that.
  def chapter_number_groups(chapters, current)
    here = chapters.index(current)
    chapters.each_with_index
      .chunk { |_, index| index.in?([ 0, chapters.size - 1 ]) || (index - here).abs <= 2 }
      .map { |shown, group| [ shown || group.one?, group.map(&:first) ] }
  end
end
