# 0023. Trying emails again

- Status: Accepted
- Date: 2026-12-26
- Issue: #68

## Context

Resend's free plan sends 100 emails a day. Past that it refuses them, and doesn't keep them or try again. Neither did the app: a
refused email became a failed job that someone had to notice and re-send by hand. Since record 0022, signing up depends on an email
too.

## Decision

- **An email that can't be sent is tried again,** up to 20 times over about 7 days, with Active Job's `retry_on`. The first tries are
  seconds apart, so a short outage hardly shows. The last are more than a day apart.
- **Any refusal counts, and any failed connection.** Resend's documentation doesn't say what it answers over SMTP at the limit. A bug
  in our own code still fails at once.
- **Each try builds the email again.** Its links are new, and a notification that isn't wanted any more is dropped.
- **Each failure is reported,** so it's on the Solid Errors page from the first one.
- **It covers every email the app sends.** The ones Solid Errors sends about errors aren't included, because the gem deals with their
  failures itself.

## Alternatives considered

- **Keeping some of the 100 for sign-up links and password resets.** The app would have to count its own emails and hold
  notifications back at a number we made up. It can be added if there are enough people for it to matter.
- **Waiting until midnight UTC, when Resend's documentation says the count starts again.** That would be too long for a short outage,
  and the app can't tell the two apart.
- **One email with a day's notifications in it.** Fewer emails, but it changes what readers get, and the limit could still be reached.
- **Paying for Resend.** $20 a month has no daily limit. It's the answer once more than 100 a day is normal, because then the emails
  waiting only grow.

## Consequences

- **An email can be up to about 9 hours later than it had to be** once the limit starts again, and more if it's been waiting for days.
  Someone waiting for a sign-up link can sign in to be sent a new one.
- **On a day the limit is reached, sign-ups and password resets wait too,** except sign-ups from an invite's link.
- **Nobody is emailed that the limit was reached,** since that email is refused as well. It's only on the Solid Errors page.
- **An email could arrive twice,** if the connection drops just after Resend accepts it.
