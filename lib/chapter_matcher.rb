# Finds which chapter of an earlier draft each chapter of a draft came from, and whether its words are different now.
# It goes by the words, because numbers change when a chapter is added, and titles can repeat. In order:
# the same words, then the most phrases in common, then the same title, or the same number if neither has a title.
class ChapterMatcher
  Match = Data.define(:earlier_id, :updated)

  # How much of the shorter chapter's phrases have to be in the other one. Two different chapters of Pride and
  # Prejudice have at most 5% in common.
  ENOUGH = 0.1

  def initialize(earlier, chapters)
    @unmatched = earlier.to_a
    @chapters = chapters.to_a
    @matches = {}
  end

  # A match for each chapter's ID. A chapter that isn't in the earlier draft has none.
  def matches
    match_words
    match_phrases
    match_titles
    @matches
  end

  private
    def match(chapter, earlier)
      @matches[chapter.id] = Match.new(earlier_id: earlier.id, updated: words_in(chapter) != words_in(earlier))
      @unmatched.delete(earlier)
    end

    def words_in(chapter) = chapter.text.squish

    def remaining = @chapters.reject { |chapter| @matches.key?(chapter.id) }

    # Not empty chapters, which are placeholders, and all the same.
    def match_words
      by_words = @unmatched.group_by { |earlier| words_in(earlier) }.except("")
      remaining.each do |chapter|
        earlier = by_words[words_in(chapter)]&.shift
        match(chapter, earlier) if earlier
      end
    end

    # The closest pair first, so a chapter can't take one that's a better match for another.
    def match_phrases
      earlier_phrases = @unmatched.to_h { |earlier| [ earlier, phrases_in(earlier) ] }
      earlier_with = Hash.new { |all, phrase| all[phrase] = [] }
      earlier_phrases.each { |earlier, phrases| phrases.each { |phrase| earlier_with[phrase] << earlier } }

      pairs = remaining.flat_map do |chapter|
        phrases = phrases_in(chapter)
        shared = Hash.new(0).compare_by_identity
        phrases.each { |phrase| earlier_with[phrase].each { |earlier| shared[earlier] += 1 } if earlier_with.key?(phrase) }
        shared.map { |earlier, count| [ count.fdiv([ phrases.size, earlier_phrases[earlier].size ].min), chapter, earlier ] }
      end

      pairs.select { |share, _, _| share >= ENOUGH }.sort_by { |share, _, _| -share }.each do |_, chapter, earlier|
        match(chapter, earlier) if !@matches.key?(chapter.id) && @unmatched.include?(earlier)
      end
    end

    def match_titles
      remaining.each do |chapter|
        same = @unmatched.select { |earlier| earlier.title == chapter.title && (chapter.title.present? || earlier.position == chapter.position) }
        earlier = same.min_by { |candidate| (candidate.position - chapter.position).abs }
        match(chapter, earlier) if earlier
      end
    end

    # Every three words in a row, each as one number, which is much faster to compare than the words.
    def phrases_in(chapter)
      before = last = 0
      chapter.text.downcase.scan(/[\p{L}\p{N}'’]+/).each_with_object(Set.new) do |word, phrases|
        phrases << [ before, last, word.hash ].hash
        before, last = last, word.hash
      end
    end
end
