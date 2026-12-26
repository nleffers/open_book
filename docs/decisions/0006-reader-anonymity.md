# 0006. Reader anonymity: pseudonyms per project

- Status: Accepted
- Date: 2026-12-19
- Issue: #16
- Amended by: 0011, 0019, 0020

## Context

Open Book is an app for writers, not readers. Nothing about a reader should follow them across the
site: no profiles, follower counts, leaderboards or reputation, and no "power readers" building a
following. Readers judge a comment, not the person who wrote it. This is to protect the writer. The
writer sees who wrote every comment, for moderation.

A writer shares a project with readers, who comment on it (#22) and reply to each other (#23). Readers
see each other's comments, but not who the other readers are.

Access is decided per project. The same account can write one project and read others, so "reader"
isn't a kind of account.

## Decision

- **A `Readership` links a user to a project.** It holds their pseudonym, and when their access was
  removed. There's no `Reader` model: the person is always a `User`.
- **The pseudonym is two random words,** such as "Quiet Heron", picked when the reader is added. It
  can't be changed, and it's never used twice in a project.
- **A different one in every project.** Each is picked on its own, so nothing about a pseudonym says
  who the reader is, or what they're called elsewhere.
- **Only the writer sees who is behind each pseudonym.** Readers see their own pseudonym, and don't
  see the list of readers or the writer's email address.
- **Removing a reader keeps the record** and sets `removed_at`. They lose access straight away, and
  their comments can stay. Adding them back creates a new record with a new pseudonym.
  A reader leaving a project (#82) works the same way.
- **Deleting an account keeps its readerships,** with no user and no access, so the reader's comments
  stay under their pseudonym. After that, the app no longer shows the writer who it was.
- **No access looks the same as not existing.** Someone who can't see a project, draft or chapter gets
  a 404 page, not "you don't have permission", so they can't find out that it's there.

## Alternatives considered

- **One pseudonym per account,** used in every project. Readers would have one name to remember, but
  it would carry a reader's reputation from project to project, which is what this is meant to
  prevent.
- **Letting readers choose their name.** People tend to reuse names, which would connect them across
  projects, or pick their real one (Claude's reasoning, not confirmed).
- **Working the pseudonym out from the user and project,** so it wouldn't have to be stored. A reader
  who was added back would get the same name again, and the method would have to stay secret, or
  someone could test guesses against it (Claude's reasoning, not confirmed).
- **Numbers,** such as "Reader 7". Simple and never runs out, but harder to tell apart in a
  conversation, and it shows the order people joined in (Claude's reasoning, not confirmed).
- **Hiding readers from the writer too.** The writer sees everyone, for moderation.
- **Deleting the record when a reader is removed.** A removed reader's comments stay, so they need
  something to belong to, and their pseudonym could otherwise be given to someone else.

## Consequences

- **It hides names, not people.** With only one or two readers, or from how someone writes, others may
  guess who a comment is from. Accepted: small groups may still recognize each other.
- **Each project has 7,140 pseudonyms** (85 adjectives and 84 nouns), and removed readers' names stay
  used. If a project ran out, adding a reader would fail. Open Mic (#27), where every commenter gets
  one, is the only place that seems likely. More words can be added without changing existing names.
  Accepted: "if i ever have 7140 users in one open mic, thats an absolute win."
- **The database isn't anonymous.** `readerships` stores the user and the pseudonym side by side,
  unencrypted, so anyone with a copy of the database can match them.
- **Later features have to keep the secret.** Anything shown or sent to readers, such as live comments
  (#22), has to use the pseudonym and never the user.
- **Chapters keep their numbers,** so a reader who can see chapters 1 and 5 can tell there are others.
- **Adding a reader shows the writer whether an email address has an account.** Sign-up already shows
  that, and both are limited to 10 tries in 3 minutes.
- **Readers aren't asked before they're added.** Email invites (#21) will change that.
- **A readership can have no user,** so code that shows one has to allow for that. People can delete
  their own account from their profile (#80).
