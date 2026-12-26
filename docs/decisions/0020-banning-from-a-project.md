# 0020. Banning someone from a project

- Status: Accepted
- Date: 2026-12-25
- Issue: #73
- Amends: 0006, 0011

## Context

A writer could remove a reader, but that isn't a ban: the reader could still read the project's Open Mic chapters, under a new
pseudonym, and accept a new invite. Someone who only came from Open Mic couldn't be kept out at all. The writer doesn't know who
those readers are, and a ban mustn't tell them.

## Decision

- **A writer can ban someone from their project, and so can a moderator, from a report.** They pick a pseudonym and give a reason,
  which the person sees.
- **It takes effect at once, on Open Mic too.** Any page of the project they have open is replaced. Their comments stay.
- **A ban is on the person, not the pseudonym.** It covers any other pseudonym they have, or would get, in that project.
- **The person is told by email,** with the project's title and the reason. The email never names the writer, who may have shared the
  piece as Anonymous.
- **They can appeal once, within 30 days,** from a link in the email that works without signing in. Whoever made the ban answers:
  the writer for theirs, moderators for theirs. Without an answer, the ban stays. It can be lifted at any time, appeal or not.
- **Deleting the account doesn't end it.** The ban then keeps a fingerprint of the email address (HMAC-SHA256, with a key made from
  the app's secret key), and applies to any account with the same address. Lifting the ban deletes it.

### What the writer isn't told

- **An invite to someone who's banned goes out as normal.** Only the person invited finds out that they can't accept it. An error
  would tell the writer who the pseudonym is.
- **Two bans can be on the same person.** If the writer bans two pseudonyms that are one person, both work as if they were two
  people. "Already banned" would give it away.

## Alternatives considered

- **Banning the pseudonym only.** The person would get a new one the next time they opened the chapter on Open Mic.
- **Keeping the email address of a deleted account.** The fingerprint does the same without storing the address.
- **Not letting banned people delete their account.** Everyone should be able to.
- **One ban for each person, shared by the writer and moderators.** The writer could lift a moderator's ban.

## Consequences

- **A different email address gets around a ban.** Sign-up doesn't check addresses yet (#125).
- **The fingerprint can be tested against a guess** by someone with both the database and the app's secret key.
- **If the app's secret key changes,** fingerprints stop matching. Bans on accounts that still exist aren't affected.
- **One case can still give an Open Mic reader away:** they're banned, the ban is lifted, they accept an invite, and the writer then bans
  their old pseudonym again. They disappear from the project's list of readers.
- **Once a ban is lifted, nothing comes back by itself.** They need a new invite, or can read on Open Mic under a new pseudonym.
