# 0007. Pandoc for converting manuscripts

- Status: Accepted
- Date: 2026-12-19
- Issue: #17
- Amended by: 0009, 0017

## Context

Writers upload a manuscript as a Word, Markdown or plain text file. Chapters are stored as HTML (0005),
so each file has to be converted.

- **The files can't be trusted.** Anyone can sign up, so a file could be broken, or built to misuse
  whatever opens it.
- **The servers are small.** Each has about 1 GB of memory, shared by the app and Postgres, and
  400-500 MB of it is usually available.
- **The file itself isn't kept.** It's deleted once it's converted, or fails to be, and backups must
  never include one.

## Decision

- **Pandoc converts Word and Markdown** (decided Dec 16). It's the only tool that covers Word, Markdown
  and the RTF inside a Scrivener project. Rails converts plain text, because Pandoc can't read it.
- **The official Pandoc 3.15 release** goes in the Docker image, checked against its checksum. CI
  installs the same version.
- **In a background job, one at a time** across all projects, with Solid Queue's `limits_concurrency`.
- **Limited:** Pandoc runs with `--sandbox`, which stops a document from pulling in other files or web
  pages. It's stopped after 60 seconds or 512 MB of memory.
- **Markdown is read as CommonMark,** plus footnotes. Pandoc's manual recommends that reader over its
  own Markdown for untrusted files.
- **The file waits in Active Storage,** on the server's disk, and not in Postgres. Its name isn't kept.
  Active Storage's own web addresses are turned off.
- **The HTML is encrypted** while it waits to be split into chapters (#19), the same way chapters are.

### Measured on staging

| File | Words | Time | Peak memory |
|---|---|---|---|
| A real first draft of a novel, in Word | 124,000 | 7-13 seconds | 221 MB |
| Generated Word file | 102,000 | 5-17 seconds | 216 MB |
| Generated Word file | 408,000 | 40 seconds | 396 MB |

With four novels queued at once, only one Pandoc ran at a time.

## Alternatives considered

- **Debian's Pandoc package.** It's the usual way to add a program to the image, and gets Debian's
  updates. But it's version 3.1.11.1, which is missing almost three years of fixes to reading Word
  files (Claude's reasoning, not confirmed).
- **The `pandoc-ruby` gem.** It was last released in 2023. The part we need is about 30 lines, and
  writing them lets the app tell a time limit from a memory limit and keep Pandoc's messages out of
  the logs (Claude's reasoning, not confirmed).
- **Keeping the waiting file in Postgres,** in an encrypted column. It would be one column instead of
  three tables. But backups could then include it: Postgres doesn't remove deleted data straight away,
  and its write-ahead log records every change.
- **Encrypting the waiting file.** The file isn't kept, so encrypting it adds little.
- **Converting during the web request.** The writer would wait on a page that hadn't loaded, and several
  uploads at once could run the server out of memory (Claude's reasoning, not confirmed).
- **Reading plain text as Markdown.** An indented paragraph could turn into a code block, and stray
  asterisks into italics (Claude's reasoning, not confirmed).

## Consequences

- **The HTML isn't safe to show yet.** Pandoc keeps script tags from Markdown files. No page shows
  converted text until it's sanitized (#18).
- **We update Pandoc ourselves.** The version is in two places, the Dockerfile and
  `.github/workflows/ci.yml`, and the checksum changes with it. Homebrew installs the latest version,
  so development can get ahead.
- **The image is 961 MB,** up from 746 MB.
- **A queue can build up.** If ten writers upload novels together, the last one waits a couple of
  minutes. Letting two run at once would need more memory than the server can spare.
- **Some things in a Word file are lost.** Pandoc leaves out Word comments, and accepts tracked changes
  as if they were final. Page breaks and centering aren't kept.
- **A failure message is short.** Pandoc's own messages could quote the manuscript, so they're thrown
  away. The app only keeps which kind of failure it was.
- **If the server dies mid-conversion,** the upload isn't retried. A job that runs every 10 minutes
  marks it as failed and deletes its file once it's 30 minutes old.
- **One at a time only holds where Solid Queue runs the jobs.** In development, Rails runs jobs inside
  the app's own process, with no limit.
- **Backups (#30) have to leave out the storage folder.**
