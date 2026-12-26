# 0019. Reports and moderators

- Status: Accepted
- Date: 2026-12-25
- Issue: #84, and the first part of #73
- Amends: 0006

## Context

Anyone on Open Book can comment on an Open Mic chapter, and an invited reader can be unkind too. Nobody could do anything about
a comment except whoever made it: a writer can remove a reader, but not delete what they said. Whoever handles that has to be
able to find out who a pseudonym is, which record 0006 says only the writer can.

## Decision

- **Every comment has a Report link,** except your own. It takes an optional note. The commenter isn't told who reported it.
- **Moderators are separate from support.** A moderator account only has the moderation pages, as a support account only has
  support's. Support answers problems with the app, and never sees reports.
- **A comment is in the list once,** however many people report it, and closing it closes every report of it. A new report opens
  it again.
- **Each report keeps a copy of the comment** as that person saw it. The copy stays if the comment, its project or the commenter's
  account is deleted, so none of those gets rid of a report.
- **Moderators see the comment, the pseudonym and the notes.** They don't see the project's title or text, or who reported it.
- **A moderator can find out who a commenter is, only from a report.** It shows them the name and email address once. Each time is
  logged, with which moderator it was, and the log is on the report's page.
- **A moderator can delete the comment.** It leaves "This comment was deleted by a moderator."
- **At most one email a day,** with how many comments were reported since the last one, and none if there weren't any. The header
  counts the open ones.

## Alternatives considered

- **An email for each report.** One bad comment could send dozens.
- **Letting support moderate.** Support would find out who readers are while helping with something else.
- **Always showing moderators who the commenter is.** Most reports can be judged from the comment alone.
- **Letting a project's writer delete readers' comments.** A writer could delete honest criticism.

## Consequences

- **A serious report can wait up to a day for its email.**
- **What a comment said outlives it** once it's been reported, even if the commenter deletes it.
- **A deleted comment's note goes too** if there's no other comment on the same words, as when commenters delete their own.
- **Moderators are made by hand,** on the server's console: `User.find_by(email_address: "…").update!(moderator: true)`.
- **There are no bans yet.** They're the rest of #73.
