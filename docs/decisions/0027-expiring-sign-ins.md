# 0027. Expiring sign-ins

- Status: Accepted
- Date: 2026-12-26
- Issue: #134

## Context

A sign-in lasted until someone signed out, changed their password or was banned. So one left behind on a shared or lost device worked for
good, and nobody could see where their account was signed in.

## Decision

- **A sign-in ends 30 days after it started,** however much it's used. NIST SP 800-63B-4, which our passwords follow (record 0004), says it
  should be no longer than that with only a password.
- **Support and moderator accounts get 24 hours,** the most NIST recommends with two steps (record 0026).
- **The server checks the age,** on every page and every live connection. The cookie also expires after 30 days, but nothing relies on it.
- **Expired sign-ins are deleted every hour,** with the IP address and browser they kept.
- **The profile page lists where someone is signed in,** with the browser, IP address and when, and a button to sign out each other device.
  The demo doesn't get the list, because everyone who tries it shares the account.
- **Signing out a device cuts off its live updates,** and so does changing or resetting the password.

## Alternatives considered

- **30 days since it was last used.** Regular users would never have to sign in again, but neither would someone else using their account.
  It also needs every visit recorded.
- **Signing staff out after an hour without using it.** NIST recommends that too, but it wasn't worth interrupting their work.
- **A button to sign out everywhere else.** Changing the password already does that.

## Consequences

- **Everyone signs in again about once a month,** and staff every day. Something they're typing when it ends is lost.
- **A page left open when a sign-in ends** can go on getting live updates until it reloads or its connection drops.
- **Signing out one device, or changing the password, briefly drops live updates on the others.** They came back within 12 seconds when tried. Anything sent in
  between shows after the next page load.
- **Browsers can say they're something else.** Edge is listed as Chrome.
