# Cleans HTML that came from a manuscript, so it's safe to show. Pandoc passes scripts and harmful links
# straight through. Uses Rails' sanitizer with our own list, because its default list drops underlining
# and tables, loads images from other sites, and lets a manuscript use the app's page styles.
module ManuscriptHtml
  def self.sanitize(html)
    Rails::HTML5::SafeListSanitizer.new.sanitize(html, scrubber: Scrubber.new)
  end

  class Scrubber < Rails::HTML::PermitScrubber
    TAGS = %w[
      h1 h2 h3 h4 h5 h6 p br hr section span blockquote pre code
      em i strong b u s del ins mark sub sup small a
      ul ol li dl dt dd
      table caption thead tbody tfoot tr th td figure figcaption
    ]
    ATTRIBUTES = %w[ start type colspan rowspan ]
    # Small capitals from Pandoc, and each paragraph's alignment or indent.
    CLASSES = [ "smallcaps", *ParagraphLayout::CLASSES ]

    # What Pandoc calls a footnote, and the place in the text it belongs to: fn1 and fnref1.
    FOOTNOTE_ID = /\Afn(ref)?\d+\z/
    FOOTNOTE_LINK = /\A#fn(ref)?\d+\z/

    def initialize
      super
      self.tags = TAGS
      self.attributes = ATTRIBUTES
    end

    # Other tags that aren't allowed leave their text behind, but nobody wrote these to be read.
    def scrub(node)
      return super unless node.name.in?(%w[ script style ])

      node.remove
      CONTINUE
    end

    protected
      def allowed_node?(node)
        super && (node.name != "a" || allowed_link?(node["href"]))
      end

      # Removes every attribute that isn't on the list, then puts back the few allowed only with certain values.
      def scrub_attributes(node)
        kept = {
          "href" => (node["href"] if node.name == "a"),
          "id" => (node["id"] if allowed_id?(node)),
          "class" => (node["class"] if node["class"].in?(CLASSES))
        }
        super
        kept.compact.each { |name, value| node[name] = value }
      end

    private
      def allowed_link?(href)
        FOOTNOTE_LINK.match?(href.to_s)
      end

      def allowed_id?(node)
        FOOTNOTE_ID.match?(node["id"].to_s)
      end
  end
end
