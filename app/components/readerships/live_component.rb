# On each of a project's pages a reader can open, so removing them can take them off it. Turbo doesn't keep a copy of the page either,
# or the Back button would bring it back.
#
# data-page gives each page a subscription of its own, here and for the other live updates. If two pages in a row shared one, the
# server could still be ending the first page's as the second starts, and end that too.
class Readerships::LiveComponent < ApplicationComponent
  def initialize(readership:)
    @readership = readership
  end

  private
    attr_reader :readership
end
