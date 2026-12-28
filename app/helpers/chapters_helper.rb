module ChaptersHelper
  # It's cleaned when it's saved too. Doing it again here means the page is safe by itself.
  def manuscript_html(html)
    sanitize(html, scrubber: ManuscriptHtml::Scrubber.new)
  end
end
