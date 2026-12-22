# 0005. Chapter storage: encrypted, compressed and immutable

- Status: Accepted
- Date: 2026-12-19
- Issue: #15

## Context

Open Book stores manuscripts that haven't been published. A project is one novel. It has numbered
drafts, and each draft has chapters in order. A chapter's text is HTML, converted from the file the
writer uploads (#17, #19).

Two things about chapters shape how they're stored:

- **They're private.** Encrypting chapter text was decided on Dec 16. Someone with a copy of the
  database, such as a stolen backup, shouldn't be able to read the manuscripts in it (Claude's reasoning, not confirmed).
- **Comments point into them.** A comment stores the position of the passage it's about, counted in
  characters (#22). If the text changed afterwards, the comment would point at the wrong words.

## Decision

- **Encrypted:** a chapter's title and text are encrypted with Active Record Encryption
  (`encrypts :title, :body_html`). Each environment has its own keys (`docs/secrets.md`).
- **Not encrypted:** project titles and descriptions, series titles, and the numbers that put things
  in order. Project titles have to be sorted, in Open Mic (#27) and in groups, and they change: the
  writer hasn't titled two of their three books yet. Drafts have nothing worth encrypting.
- **Compressed:** Rails compresses the text with zlib before encrypting it. That's its default, and
  it has to happen in that order, because encrypted data doesn't compress.
- **Immutable:** chapter text can't be changed after it's created (`attr_readonly :body_html`). A
  revised chapter goes in a new draft. The title, position and whether readers can see the chapter
  can still change.
- **Deleted only with its draft:** deleting a project deletes its drafts and their chapters. Deleting
  one chapter on its own is refused.
- **Draft numbers are never reused.** If draft 3 is deleted, the next one is draft 4. The project
  keeps the last number it gave out (`projects.last_draft_number`), because a deleted draft can't.

## Alternatives considered

- **No encryption in the app,** relying on access to the servers and encrypted backups. It's simpler
  and keeps the text searchable, but any copy of the database that gets out can be read (Claude's reasoning, not confirmed).
- **Encrypting only the text.** Chapter titles come from the manuscript and can give away the plot.
  They're only ever listed in chapter order, and the writer has no wish to sort chapters any other
  way, so the database never has to sort or search them.
- **Storing the encrypted text as binary,** with Rails' MessagePack format. It's smaller: 30 KB of
  this repo's docs takes 11 KB instead of 15 KB. But it isn't the default, and it needs a binary
  column and the `msgpack` gem (Claude's reasoning, not confirmed).
- **Editable chapters,** with comments moved to fit or a history of versions. Replacing a chapter
  would lose its comments, so a revised chapter goes in a new draft (decided Dec 16).
- **A database trigger to refuse changes to the text.** It would also stop raw SQL, which the model
  rule can't. But `db/schema.rb` can't hold triggers, so the project would have to switch to
  `db/structure.sql` (Claude's reasoning, not confirmed).

## Consequences

- **The database can't search or sort chapter titles or text.** Searching inside a manuscript would
  need another approach.
- **It doesn't protect against someone who gets into the app's server.** The server holds the key, as
  it has to in order to show a chapter.
- **Losing the keys loses the manuscripts.** A database backup can't be read without them, so they're
  backed up separately (`docs/secrets.md`), and testing a restore includes decrypting a chapter (#30).
- **Storage:** 30 KB of this repo's docs is stored as 15 KB. Without compression it would be 40 KB,
  because the encrypted result is saved as Base64 text. Very short values grow: an 11-character title
  takes 86 bytes.
- **Old encryption keys have to be kept.** Rails' method for re-encrypting a record refuses to write
  read-only text, so existing chapters stay on the key they were created with.
- **The rules live in the models.** `update_all`, `delete_all` and raw SQL skip them, so app code
  shouldn't use those on chapters. Assigning new text raises an error, but editing the string in
  place doesn't: the change is just never saved.
- **An empty chapter is allowed,** so a writer can leave a placeholder: for example, the chapters of a
  second point of view they haven't written yet. Filling it in takes a new
  draft, like any other change.
- **A mistake in one chapter means uploading a new draft.** So a bad split of an uploaded file is
  hard to undo, which #19 has to allow for.
- **Listing chapters loads their text too,** unless the query leaves that column out. The draft page
  (#20) should leave it out.
- **The HTML isn't safe to show yet.** Nothing cleans it until #18.
