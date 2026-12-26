# 0008. Sanitizing converted HTML

- Status: Accepted
- Date: 2026-12-19
- Issue: #18
- Amended by: 0009, 0017

## Context

Manuscripts are converted to HTML (0007), and readers will see that HTML in their browsers (#20). Pandoc
doesn't make it safe. Script tags in a Markdown file come straight through, and so do `javascript:` links
in a Word file. If one were shown, it could act as whoever was reading, with their access.

Anyone can sign up and upload, so any manuscript could hold something harmful.

## Decision

- **Everything is sanitized with Rails' own sanitizer,** using our own list of what's allowed
  (`ManuscriptHtml`). Anything not on the list is removed.
- **Kept:** paragraphs, headings, line and scene breaks, italics, bold, underline, strikethrough,
  highlights, small caps, superscript and subscript, centered and right-aligned text (#66), quotes, lists, tables, code and footnotes.
- **Removed:** scripts, styling, images, forms, embedded pages, links to other sites, and every class, ID
  and attribute the list doesn't name. The text inside most removed tags stays.
- **It runs in the models,** with `normalizes`, whenever an upload's or a chapter's HTML is set. Code that
  creates a chapter can't forget to do it.
- **Uploads keep links within the document,** such as a contents page, because they show which headings
  are chapters (#19). Chapters only keep footnote links.
- **A Content Security Policy is the second layer.** It tells browsers to only run this app's own
  scripts, so a script the sanitizer missed still wouldn't run. It wouldn't stop a harmful link (Claude's reasoning, not confirmed).

## Alternatives considered

- **Rails' default list.** It's safe against scripts, but doesn't suit manuscripts. It drops underlining
  and tables. It also keeps classes, so a manuscript could use the app's own page styles to cover the
  page, and images from other sites, which would tell that site who opened the chapter and when.
- **Sanitizing when a chapter is shown,** and storing what Pandoc produced. A better list would then apply
  to old chapters too. But comments are stored as positions in the chapter's text (#22), so a change to
  the list could leave them pointing at the wrong words.
- **Turning off raw HTML in Pandoc.** Its Markdown reader for untrusted files doesn't have that option,
  and it wouldn't help with links.
- **Keeping links to other sites.** A writer could send readers to a harmful site from inside a chapter.
  A novel rarely needs them (Claude's reasoning, not confirmed).
- **The session's ID as the policy's one-time code,** which Rails suggests. It's blank on someone's first
  visit, and that blocked all our JavaScript in testing. Each page gets a random code instead.

## Consequences

- **Old chapters don't change if the list does,** because their text can't be changed (0005). If something
  harmful were found in the list, they'd need a migration that goes around that rule.
- **Images are lost,** which matters most for non-fiction.
- **Text that looks like a tag is lost from Markdown files.** A writer who types `<sighed>` loses that
  word. Word and plain text files aren't affected.
- **Plays and screenplays lose their layout.** That happens in Pandoc, before this.
- **New features have to fit the policy.** Inline scripts, inline styles and files from other sites are
  blocked unless they're allowed in `config/initializers/content_security_policy.rb`.
- **Raw SQL and `update_all` skip it,** like the other rules in the models (0005).
- **The reading page (#20) will trust what's stored.** It has to output the text as HTML, not escaped, and
  that's only safe because it was cleaned when it was saved.
