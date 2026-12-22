# 0010. Importing Scrivener projects

- Status: Accepted
- Date: 2026-12-20
- Issue: #28

## Context

Many novelists write in Scrivener, and shouldn't have to export to Word to share a draft here. Importing a
Scrivener project directly was a requirement from the start. A Scrivener
project (`.scriv`) is a folder. It holds an outline in XML (the `.scrivx` file) and each scene's text in its own
RTF file. Its Draft folder is the book, but writers can arrange that however they like, and some keep several
drafts in it.

## Decision

**The writer uploads the project itself, zipped.** Chrome on a Mac zips it when the writer chooses it. In
Firefox on a Mac and on Windows, the writer has to zip it first: the file picker won't choose the `.scriv`
itself. It's uploaded and converted the same way as a Word file (0007,
0009), and deleted as soon as its chapters are saved.

**The outline decides the chapters.**

- A folder of scenes is a chapter, named after the folder. A scene outside any chapter folder is a chapter too.
- They stay in Scrivener's order, unless the writer numbered them (0009), with a break between scenes. Empty scenes are left out.
- A chapter that's only called "Chapter" is shown with its number, such as "Chapter 5".

**The writer chooses when there could be several drafts.** If the Draft folder has more than one folder with
chapters in it, the app lists them. Each one the writer ticks becomes its own draft, or everything becomes one
draft. The app can't work this out itself, because "Draft 1" and "Draft 2" look the same to it as folders for two
points of view. If nobody chooses within about 30 minutes, the file is deleted.

**A Scrivener project always starts new drafts,** because it's a whole book.

**Only the outline and the Draft folder's scenes are read,** up to 50 MB unpacked, and nothing is written to disk.
The `rubyzip` gem opens the zip, and Pandoc converts each scene.

**Change to 0009:** a chapter called "Chapter 0" counts as a prologue, for Word files too.

### What it was tried on

Four real Scrivener 3 projects from a Mac, with 10,900 to 123,000 words in up to 167 scenes. Every chapter came
through. Each project took 5 seconds or less on a laptop.

## Alternatives considered

- **Asking writers to export to Word.** It's extra work for every draft.
- **Sending only the files that are needed.** The browser would have to open the project to pick them out, and
  neither browser lets a web page choose a `.scriv` as a folder (tried in Chrome and Firefox on a Mac).

## Consequences

- **The whole project is uploaded,** with its research and snapshots, even though the app doesn't read them. A
  project with a lot of pictures in it can be over the 10 MB limit.
- **Only the current text is imported, not snapshots.** Readers should critique the latest draft, not old
  ones. Snapshots still have to be handled (#55).
- **Chapters grouped by point of view stay grouped,** unless every one has its own number. A writer who
  groups them without numbers can't expect the app to work out the order.
- **The names of folders above the chapters are lost,** such as "Part Two".
- **Only Scrivener 3 projects work.** A project made on Windows imports the same way (tried Dec 21).
