# 0017. Other forms of writing

- Status: Accepted
- Date: 2026-12-25
- Issue: #71
- Amends: 0007, 0008, 0009, 0010

## Context

The app was built for novels: everything was split into chapters and called a chapter. Writers also have plays, screenplays,
comics, poems, short stories and essays. A play has acts, a page of a script is mostly centered or indented text, and a poem's
title is part of the poem.

A Scrivener project says a lot about what's in it. A Word file doesn't, and neither does a paste.

## Decision

**A Scrivener project is never asked about.** The app reads what it is from the project:

- **What to call its parts:** act, scene or page, if that's the type Scrivener gives most of them. Otherwise poem or section, if
  the project has the export format of one of Scrivener's poetry or non-fiction templates. Otherwise chapter.
- **Whether to show the titles of documents inside a chapter:** if the format the writer last exported with shows them, and that
  format is saved in the project.
- **Scrivener's placeholders:** `<$n>` and `<$sn>` become numbers. The rest are left out.
- **Footnotes in the sidebar** become real footnotes. Comments in the sidebar are private, and still aren't imported.

**For a Word file or a paste that starts a new draft, the writer chooses from a list,** with nothing chosen for them:

| Choice | Its parts are called | Besides headings, one starts at a line like |
|---|---|---|
| Novel or other book | Chapter | "Chapter 1" |
| Short story | Scene | "Scene 1" |
| Poems | Poem | None, because any short line could be part of a poem |
| Stage or radio play | Act | "ACT ONE" |
| Screenplay or TV script | Scene | "INT. LIGHTHOUSE - NIGHT" or "Scene 1" |
| Comic script | Page | "PAGE ONE" |
| Essay, paper or other non-fiction | Section | "Chapter 1" |

**The word is saved on the draft,** and its pages, notifications and emails use it. In the code, and in text that's about every
project, they're all still chapters.

**Alignment and indents are kept, for every form.** Pandoc drops them, so the app puts a mark at the start of each paragraph that
has either, and swaps the marks for classes afterwards. An indent is a share of the page's width, so it fits a phone. An indent of the
first line alone, as in most novels, is one size for everyone.

### What it was tried on

The 20 templates that come with Scrivener on a Mac, and its tutorial. Each got the right word, and compared with the import
before this, no text was lost. A 130,000-word Word file took about 0.1 seconds and 62 MB of memory more than before.

## Alternatives considered

- **Asking about every upload.** A Scrivener project already has the answer, and two formats that import the same way, such as
  APA and MLA papers, shouldn't be two choices.
- **Guessing what a Word file is.** Centered lines could be a script or a poem, and a wrong guess names and splits it wrongly.
- **Another converter that keeps layout.** Pandoc is the only one we found that covers both Word and RTF (0007).

## Consequences

- **A novel with indented first lines has both the indents and the gaps between paragraphs.** Printed books usually have only the
  indents.
- **A paragraph that's indented in Word stays a paragraph.** Pandoc made it a quote.
- **Poems in Word need headings.** Nothing else shows where one ends and the next starts.
- **A Word file with more than 10 MB of text and formatting inside it** is converted without its layout, to save memory. A novel's
  is about 4 MB.
- **A project made from a blank template has chapters,** whatever is in it, unless the writer uses Scrivener's section types.
- **Drafts from before this don't change.** The file has to be uploaded again.
- **Pasting still drops indents,** as it did before (#66).
