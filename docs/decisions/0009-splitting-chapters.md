# 0009. Splitting a manuscript into chapters

- Status: Accepted
- Date: 2026-12-19
- Issue: #19
- Amends: 0007, 0008
- Amended by: 0017

## Context

Writers upload one Word file, often a whole novel, and readers read it a chapter at a time. Nothing in a
file reliably says where chapters start: some writers use heading styles, and some just type "Chapter 1".

## Decision

**One background job converts the file, splits it and saves the chapters.** The writer chooses a file, and
whether it starts a new draft or adds to the current one. Either every chapter is saved, or none are. The
chapters start hidden from readers.

**It splits at the first of these it finds:**

1. The headings the contents page links to
2. Headings with names like "Chapter 1"
3. The biggest level of heading used more than once
4. Short typed lines, such as "Chapter 1", "Chapter One: The Storm" or "Epilogue"
5. A single heading, or else the whole file is one chapter

**A prologue is chapter 0,** if it's marked as one, with a heading or a typed line. Any other text before
chapter 1 is part of chapter 1.

**A chapter keeps the number its writer gave it** (added in #20). "Chapter 17: The Storm" or "17. The Storm" is
number 17, titled "The Storm", even if some numbers before it are missing. If the numbers can't all be used, because
a chapter has none or two have the same one, they're numbered in the order they're saved. A prologue at the start and
an epilogue at the end don't need a number. This is so the chapter list on the reading page shows the writer's own
numbers: in one Scrivener draft, the 11th chapter saved was the writer's Chapter 17.

**Only the contents page and blank headings are left out.** A heading with no text under it still becomes a
chapter, because a writer may be holding its place. Footnotes go into the chapter they belong to, and keep
their numbers.

**Changes to 0007:**

- Word files only, up to 10 MB. Markdown and plain text are gone: novels aren't written in them. Importing
  a Scrivener project directly comes next (#28).
- Converting can take 3 minutes instead of 60 seconds. A 408,000-word file took 40 seconds in one test, and
  more than 60 when the server was busy.
- A writer can only upload one file at a time, and waits for it to finish before starting another.
- The converted HTML isn't stored, because the chapters are saved straight away.

**Change to 0008:** links to headings aren't kept anywhere now, for the same reason.

### What it was tried on

A real first draft of a novel, in Word, has 51 chapters, and its headings and linked contents page give
exactly those. That was checked with an earlier version. The rules for typed lines were worked out on eight
Project Gutenberg novels in plain text, which Claude downloaded on its own. They haven't been tried on writers'
Word files.

## Alternatives considered

- **A page where the writer reviews the split before it's saved.** It was built, then taken out: nobody
  asked for it. A writer can get a different split by using heading styles in Word (Claude's reasoning, not confirmed).
- **Saving the chapters during the web request.** On staging, saving 45 chapters took longer than the 30
  seconds the proxy allows.

## Consequences

- **A wrong split can't be fixed in the app.** The writer fixes the headings in Word and uploads the file
  again as a new draft. Drafts can't be deleted from the pages yet. A badly ordered file isn't refused, but
  the app can't be expected to sort it out for the writer.
- **Some files can't be split here.** Pandoc drops page breaks. Writers who only use those, or bare
  numbers, have to add headings, or upload a chapter at a time.
- **Only a contents page made of links is left out,** which is what Word makes. A typed one isn't recognized.
- **Word's own Title, Subtitle and Author styles are lost.** Pandoc treats them as facts about the file, not
  as text.
- **Typed lines are only recognized in English,** and only with a word like "Chapter". "I. A Scandal in
  Bohemia" isn't.
- **A file made to use up memory can slow the site down.** On staging, one with 100,000 line breaks made it
  almost unusable for about 10 minutes. Real manuscripts come first.
