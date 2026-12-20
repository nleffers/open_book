# 0009. Splitting a manuscript into chapters

- Status: Accepted
- Date: 2026-12-19
- Issue: #19
- Amends: 0007

## Context

Writers upload one file, often a whole novel, and readers read it a chapter at a time. Nothing in a file
reliably says where chapters start: some writers use heading styles, and some just type "Chapter 1".

A wrong split is hard to undo. A chapter's text can't be changed, and a chapter can't be deleted without
its draft (0005).

## Decision

**The app suggests a split, and the writer always reviews it before anything is saved.**

It tries these in order, and uses the first that finds chapters:

1. The level of heading that the contents page links to
2. Heading styles, at the level that looks like chapters: one with names like "Chapter 1", or else the
   biggest that's used more than once
3. Short typed lines, such as "Chapter 1", "Chapter One: The Storm" or "Epilogue"
4. A single heading, or else the whole file as one chapter

On the review page, the writer sees each chapter's title, word count and opening words. They can:

- choose another way to split it
- untick anything that isn't a chapter, so its text joins the chapter before it
- start a new draft, or add to the end of the current one
- cancel, which deletes the upload

**Text before the first chapter is the writer's choice:** leave it out, or keep it as a chapter called
"Front matter". They're only asked when there is some.

**Nothing else is dropped without asking,** except the contents page and blank headings. A heading with no
text under it still becomes a chapter, because a writer may be holding its place. Footnotes go into the
chapter they belong to, and keep their numbers.

**Limits:** 10 MB for Word files, and 3 MB for Markdown and plain text, where the same size holds far more
words. Converting can now take 3 minutes instead of the 60 seconds in 0007: a 408,000-word file took 40
seconds in one test and more than 60 when the server was busy. A file that converts to more than 100,000
HTML tags is refused, because reading them would take more memory than the server has to spare. The
408,000-word file has 60,000. An upload nobody reviews is deleted after a
week.

### What it was tried on

| Manuscript | Result |
|---|---|
| A real first draft of a novel, in Word | 51 chapters, from its headings and linked contents page. Checked with an earlier version |
| *Alice in Wonderland*, *Dorian Gray*, *Dracula*, *A Tale of Two Cities*, *Moby-Dick* and *Pride and Prejudice*, as plain text | Every chapter found, and typed contents pages left out |
| *Frankenstein*, as plain text | All 24 chapters. Its opening letters count as text before the first chapter |
| *The Adventures of Sherlock Holmes*, as plain text | None found: its stories have titles like "I. A Scandal in Bohemia" |
| A Word file with parts and chapters | Split at the chapters |
| A Word file with only page breaks | None found: Pandoc drops page breaks |

## Alternatives considered

- **Saving the split without a review.** It's right for most of these books, but not all, and a wrong one
  can't be fixed without starting a new draft.
- **Always leaving out the text before the first chapter.** That suits a title page, but would lose
  *Frankenstein*'s opening letters, which are 5,600 words of the story.
- **Always keeping it.** Most manuscripts would start with a chapter that's only a title page.
- **Asking writers to mark chapters in a set way.** They'd have to change a finished manuscript before
  they could upload it.

## Consequences

- **The suggestion can be wrong.** It only has to be right often enough that the review is quick.
- **Some files can't be split here.** Writers who only use page breaks or bare numbers have to add headings,
  or upload a chapter at a time. Adding to the current draft makes that possible.
- **A contents page that's typed without links can end up before the first chapter,** where the writer can
  leave it out.
- **Word's own Title, Subtitle and Author styles are lost.** Pandoc treats them as facts about the file, not
  as text, so the writer isn't asked about them.
- **Typed lines are only recognized in English.**
- **The review page splits the manuscript again each time it's shown,** so nothing extra is stored.
- **Plain text in UTF-16 is refused,** because it can't be told from a file that isn't text.
