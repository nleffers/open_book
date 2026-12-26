# 0021. Banning someone from the whole app

- Status: Accepted
- Date: 2026-12-26
- Issue: #73

## Context

A ban from one project (record 0020) leaves someone free to do the same in the next one, and a writer can't be banned from their
own project at all. Moderators needed a way to keep someone off Open Book, and to decide what happens to that person's writing.

## Decision

- **Only a moderator can do it, from a report, with a reason.** That includes comments a writer made on their own project. Demo,
  support and moderator accounts can't be banned.
- **It takes effect at once.** They're signed out everywhere, and the pages they have open are replaced. Signing in says the account
  is banned, but only with the right password.
- **Their projects are hidden from everyone,** with their Open Mic chapters and invites. Readers see the same as if they'd lost
  access, and aren't told why. Lifting the ban brings everything back, readers included.
- **Their comments on other people's projects stay.** A moderator can still delete them one at a time.
- **They can appeal once, within 30 days,** as with a project ban. Moderators answer.
- **Their projects are deleted for good** a day after an appeal is turned down, or after 30 days without one. Nothing is deleted
  while an appeal waits, however long that takes. The email about the ban gives the date.
- **They can't sign up again with the same address.** If the account is deleted, the ban keeps the address's fingerprint, as in
  record 0020. A change of address that's waiting to be confirmed is cancelled, because it would free the old one.

## Alternatives considered

- **Deleting the projects straight away.** A ban made by mistake couldn't be undone.
- **Deleting them as soon as an appeal is turned down.** The day in between leaves time to undo a wrong click.
- **Keeping them hidden forever.** Open Book would go on storing the writing of someone who can't get to it.
- **Disconnecting live updates at the same moment as replacing the page.** The disconnect can overtake the new page. In a test,
  2 out of 15 pages were left as they were. It now happens 5 seconds later.

## Consequences

- **Deleted projects can't be brought back.** There are no backups yet (#30), and lifting the ban later only gives the account back.
- **Readers lose the comments they made** on a project that's deleted, as when a writer deletes it.
- **A different email address gets around it.** Sign-up doesn't check addresses yet (#125).
- **Only comments can be reported,** so writing that's abusive by itself can't lead to a ban.
