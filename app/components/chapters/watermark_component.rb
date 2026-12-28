# Marks a chapter's sheet as seen by someone: a reader's pseudonym, or "Support". The marks are fixed to the window, so they don't
# move while the text scrolls past, and clip-path cuts them off at the sheet's edges. The pattern repeats one tile, with a second row
# that's half a tile along. A page with two of these gives the second an id of its own.
class Chapters::WatermarkComponent < ApplicationComponent
  def initialize(mark:, id: "watermark")
    @mark = mark
    @id = id
  end

  private
    attr_reader :mark, :id

    # Wide enough for the mark.
    def width
      mark.length * 11 + 110
    end
end
