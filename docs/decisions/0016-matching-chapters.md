# 0016. Matching chapters between drafts

- Status: Accepted
- Date: 2026-12-25
- Issue: #118

## Context

Readers need to know which chapters of a draft are new, and which were updated since the last one. Each draft is a separate
set of chapters, and nothing says which chapter in one was which in the other. The number isn't enough, because adding a
chapter moves every one after it. The title isn't either: some have none, and in some books they repeat.

## Decision

**The app works it out from the words,** in this order, and never uses an earlier chapter twice:

1. The same words: it's the same chapter, and has no label.
2. The most three-word phrases in common, if that's at least a tenth of the shorter chapter's: "Updated".
3. The same title, or the same number if neither has a title: "Updated".
4. Anything else is "New".

**It compares with the last earlier draft readers could see,** and a chapter they couldn't see in it counts as new. The labels
are for readers, so they go by what readers know.

**Any different word counts as updated.** Formatting on its own doesn't.

**The result is cached, not saved in a table.** It's worked out from chapters that never change (0005), so it can always be
worked out again, and it needed no migration and no pass over the drafts that already existed.

### What it was tried on

*Pride and Prejudice*, 61 chapters. It made no mistakes with a chapter added, removed, or all of them shuffled, or with 70% of
the sentences replaced. The changes were random, not a real writer's. Two different chapters had at most 5% of their phrases in
common, so a tenth is about twice that.

## Alternatives considered

- **The writer marks each chapter.** It would always be what they meant, but it's work for every draft, and easy to forget.
- **Going by the number.** One added chapter would make every later one look updated.
- **Saving the match when chapters are added.** Which draft readers last saw can change later, when the writer hides or shows
  chapters.

## Consequences

- **A chapter split in two** is one "Updated" and one "New", and two joined into one are one "Updated".
- **Fixing one typo marks a chapter as updated.**
- **It doesn't say what changed inside a chapter.** The writer's notes on the draft can.
