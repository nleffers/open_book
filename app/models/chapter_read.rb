# A chapter this reader has opened. Only they can see it.
class ChapterRead < ApplicationRecord
  belongs_to :user
  belongs_to :chapter
end
