# 0025. Limiting one person's emails

- Status: Accepted
- Date: 2026-12-26
- Issue: #132

## Context

Everyone shares the 100 emails a day that Resend sends for free. Several actions send one to any address that's typed in, and each could
be done 10 times every 3 minutes. So one person could use up the day's emails, and nobody else could sign up or reset a password.

## Decision

- **Someone who's signed out gets 20 tries a day,** counted by IP address. Signing up, asking for a password reset, and signing in to
  an account that isn't confirmed all count towards the same 20.
- **Someone who's signed in gets 20 a day too,** counted by account. Inviting a reader and changing their own email address count.
- **It's Rails' own rate limit** (`app/controllers/concerns/email_limit.rb`), added to the shorter ones. The day starts at the first
  try.

## Alternatives considered

- **10 a day.** One person could use less, but everyone in a school or café has the same IP address, and mistyped forms count.
- **Counting emails instead of tries.** It would be fairer to someone who gets the form wrong, but Rails' limit counts requests, and the
  app would need its own.
- **A limit for the whole app,** to keep some emails back. Someone could use that up as well, and stop everyone else from signing up.
- **A CAPTCHA.** It would send everyone's visit to another company, and make signing up harder.

## Consequences

- **One person can use at most a fifth of the day's emails,** or two fifths with an account.
- **Someone with several IP addresses,** such as from a VPN, can still use them up.
- **A writer inviting more than 20 readers** has to send the rest the next day.
- **Telling readers about new chapters isn't limited.** They accepted an invite and can turn the emails off.
