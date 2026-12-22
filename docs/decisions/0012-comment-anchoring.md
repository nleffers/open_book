# 0012. Comment anchoring

- Status: Accepted
- Date: 2026-12-20
- Issue: #22

## Context

Readers and the writer comment on passages of a chapter: a few words, a sentence, or text across
paragraphs. Each comment has to point at the same words every time the chapter is shown, to everyone.

Chapters never change once they're saved (0005), so a position in a chapter's text stays right forever.
Their text is encrypted, so nothing about a comment should store a readable copy of it.

## Decision

**A comment stores where its passage starts and ends, counted in characters of the chapter's text as the
browser shows it.** The browser works the positions out from the selection (`Range.toString()` from the
start of the chapter to each end), and turns them back into a range by counting through the chapter's
text nodes. Formatting doesn't change the count, because only text is counted.

**The selected words aren't saved.** The positions are enough, and saving the words would put a readable
copy of encrypted chapter text in the comments table.

**Comments on exactly the same words share a passage,** and show together in one box, oldest first.
There's no separate passages table: a passage is its chapter, start and end.

**Highlights use the browser's CSS Custom Highlight API,** which colours a range without changing the
page's HTML, so the text that positions count is never altered. Each passage goes in one of three
see-through layers, so where passages overlap, the colour is darker.

**At most 3 passages can cover any word.** The browser checks before offering the comment field, and
`Comment` checks again when saving. A comment on exactly the same words as an existing passage always
joins it and doesn't count. A passage that only touches another doesn't overlap it.

## Alternatives considered

- **Saving the selected words, to find the passage again if the positions went wrong.** Chapters
  don't change, so the positions can't go wrong, and the words would be unencrypted chapter text (Claude's reasoning, not confirmed).
- **Wrapping passages in `<mark>` elements.** It works in older browsers, but it changes the page's
  HTML, and overlapping passages mean splitting elements apart (Claude's reasoning, not confirmed).
- **No limit on overlapping passages.** Each overlap is another shade, and there are only so many
  that can be told apart. Without a limit, someone would pile on comments to see how dark it gets.

## Consequences

- **The positions depend on the chapter's HTML staying exactly as it was saved.** Changing the
  sanitizer so that old chapters display differently would move every comment on them (0008).
- **Browsers without the Highlight API** (it's been in all major browsers since June 2025) show no
  highlights. Comments can still be found by hovering and selecting, but nothing shows where they are.
- **Someone who wants to comment where 3 passages already overlap** has to add to one of them, or
  choose words that overlap fewer.
