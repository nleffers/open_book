# The demo (#31): a writer's account with a project, two drafts, readers, comments, votes and an Open Mic posting, for
# "Try the demo" on the sign-in page. The text is the first five chapters of Pride and Prejudice, which is in the public
# domain, from Project Gutenberg (ebook 1342), in db/seeds/pride_and_prejudice. The comments are made up.
#
# Demo accounts can't change anything (ApplicationController), and their passwords are random and never shown, so
# nobody signs in as them except through the button. Running this again changes nothing.

def demo_user(email_address, name, pen_name = nil)
  User.find_or_create_by!(email_address:) do |user|
    password = SecureRandom.base58(32)
    user.assign_attributes(name:, pen_name:, password:, password_confirmation: password, adult_confirmation: "1", demo: true, email_address_confirmed_at: Time.current)
  end
end

# A chapter's paragraphs as HTML. _Underscores_ mark italics in Gutenberg's text.
def demo_chapter(number)
  paragraphs = Rails.root.join("db/seeds/pride_and_prejudice/chapter_#{number}.txt").read.split("\n\n")
  html = paragraphs.map { |paragraph| "<p>#{ERB::Util.html_escape(paragraph.strip).gsub(/_(.+?)_/, '<em>\1</em>')}</p>" }.join("\n")
  { title: "Chapter #{number}", body_html: html }
end

# A comment on the first place this text appears in the chapter, counted the way the reading page counts it.
def demo_comment(chapter, readership, passage, body)
  start_offset = Nokogiri::HTML5.fragment(chapter.body_html).text.index(passage) or raise "#{passage.inspect} isn't in #{chapter.display_title}"
  chapter.comments.create!(readership:, body:, start_offset:, end_offset: start_offset + passage.length)
end

writer = demo_user("demo@example.com", "Demo Writer", "Jane Austen")
readers = (1..3).map { |number| demo_user("demo-reader-#{number}@example.com", "Demo Reader #{number}") }

project = Project.find_or_create_by!(writer:, title: "Pride and Prejudice") do |new_project|
  new_project.description = "A demo project: the first chapters of Jane Austen's novel, which is in the public domain."
end

if project.drafts.none?
  first = project.drafts.create!
  first.add_chapters((1..3).map { |number| demo_chapter(number) })
  first.make_viewable_only(first.chapters.ids)

  second = project.drafts.create!(notes: "Added chapters 4 and 5. Chapter 3 is the ball: does Darcy come across as too cold, too soon? Chapter 5 isn't ready for readers yet.")
  second.add_chapters((1..5).map { |number| demo_chapter(number) })
  second.make_viewable_only(second.chapters.where(position: 1..4).ids)

  ada, ben, cy = readers.map { |reader| project.readerships.create!(user: reader) }
  opening = second.chapters.find_by!(position: 1)
  ball = second.chapters.find_by!(position: 3)

  first_line = demo_comment(opening, ada, "It is a truth universally acknowledged", "What a first line. I want to quote it everywhere.")
  ironic = demo_comment(opening, ben, "It is a truth universally acknowledged", "Is this ironic? I can't tell whether the narrator believes it.")
  demo_comment(opening, nil, "It is a truth universally acknowledged", "It's meant to be read both ways.")
  demo_comment(opening, cy, "Mr. Bennet made no answer.", "His silences are funnier than her speeches.")
  tolerable = demo_comment(ball, ada, "She is tolerable", "Ouch. This is where I started to dislike him.")
  detest = demo_comment(ball, ben, "I quite detest the man.", "Same, but I suspect that will change.")

  first_line.votes.create!(readership: ben, agree: true)
  ironic.votes.create!(readership: cy, agree: true)
  ironic.votes.create!(readership: ada, agree: false)
  tolerable.votes.create!(readership: cy, agree: true)
  detest.votes.create!(readership: cy, agree: false)

  Posting.create!(chapter: opening, title: "The famous first chapter", show_pen_name: true)
end
