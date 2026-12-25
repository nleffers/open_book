require "rails_helper"

RSpec.describe ChapterMatcher do
  # Words that no other chapter has.
  def prose(name, words: 100) = (1..words).map { |number| "#{name}#{number}" }.join(" ")

  # Lists of a title and text. The earlier draft's IDs are 1, 2, 3, and the new one's 101, 102, 103.
  def matches(earlier, now)
    build = ->(list, first_id) { list.each_with_index.map { |(title, text), index| Chapter.new(id: first_id + index, title:, position: index + 1, body_html: "<p>#{text}</p>") } }
    found = described_class.new(build.(earlier, 1), build.(now, 101)).matches
    now.each_index.map { |index| found[101 + index]&.then { |match| [ match.earlier_id, match.updated ] } }
  end

  let(:lamp) { [ nil, prose("lamp") ] }
  let(:storm) { [ nil, prose("storm") ] }
  let(:harbour) { [ nil, prose("harbour") ] }

  it "finds the same words, whatever their number is" do
    expect(matches([ lamp, storm ], [ lamp, harbour, storm ])).to eq([ [ 1, false ], nil, [ 2, false ] ])
  end

  it "doesn't count formatting or spacing as different words" do
    expect(matches([ [ nil, "The lamp  went out." ] ], [ [ nil, "The <em>lamp</em> went out." ] ])).to eq([ [ 1, false ] ])
  end

  it "finds an updated chapter by its phrases, even if its number and title are different" do
    updated = [ "The Gale", prose("storm").sub("storm50", "wind") ]
    expect(matches([ lamp, storm ], [ harbour, lamp, updated ])).to eq([ nil, [ 1, false ], [ 2, true ] ])
  end

  it "gives a chapter to the one that's most like it" do
    closer = [ nil, "#{prose("lamp")} And then it went out." ]
    further = [ nil, "#{prose("lamp", words: 30)} #{prose("harbour")}" ]
    expect(matches([ lamp ], [ further, closer ])).to eq([ nil, [ 1, true ] ])
  end

  it "finds a rewritten chapter by its title, the nearest one if it repeats" do
    before = [ "Miles", "Ryan", "Miles", "Ryan" ].each_with_index.map { |title, index| [ title, prose("old#{index}") ] }
    now = [ [ "Miles", prose("new0") ], [ "Ryan", prose("old1") ], [ "Miles", prose("new2") ], [ "Paul", prose("new3") ] ]
    expect(matches(before, now)).to eq([ [ 1, true ], [ 2, false ], [ 3, true ], nil ])
  end

  it "finds a rewritten chapter by its number if neither has a title" do
    expect(matches([ lamp, storm ], [ lamp, harbour ])).to eq([ [ 1, false ], [ 2, true ] ])
    expect(matches([ lamp, [ "The Storm", prose("storm") ] ], [ lamp, harbour ])).to eq([ [ 1, false ], nil ])
  end

  it "doesn't use an earlier chapter twice" do
    expect(matches([ lamp ], [ lamp, lamp ])).to eq([ [ 1, false ], nil ])
  end

  it "takes chapters with no words" do
    expect(matches([ [ "Later", "" ] ], [ [ "Later", prose("lamp") ], [ "Epilogue", "" ] ])).to eq([ [ 1, true ], nil ])
    expect(matches([ [ "Later", "" ] ], [ [ "Later", "" ] ])).to eq([ [ 1, false ] ])
  end
end
