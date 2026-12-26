# 0022. Confirming email addresses at sign-up

- Status: Accepted
- Date: 2026-12-26
- Issue: #125
- Amends: 0011, 0014

## Context

Signing up didn't check that the email address belonged to whoever typed it. An account gets what's sent to its address, invites
included, and since #94 invites can be accepted in the app, without the link in the email. A ban from the app (0021) could be
avoided by signing up again with a made-up address. Record 0014 only covered changing an address.

## Decision

- **Nobody can sign in until their address is confirmed.** Signing up emails a link that works for 7 days. Signing in before then,
  with the right password, sends a new one.
- **The link's page asks for the password,** then confirms the address and signs them in. The link shows that someone can read the
  address's email, and the password shows that they're who signed up.
- **Resetting a password confirms the address too,** since that link goes to the same inbox. It's how someone takes over an account
  that another person made with their address.
- **Signing up from an invite's link skips the email,** if the address is still the invited one. The link was only sent there.
- **Accounts from before this count as confirmed.**

## Alternatives considered

- **Only a Confirm button, as for changing an address (0014).** Someone could sign up with another person's address and wait for them
  to press it. They'd then have a working account with that address, and know its password.
- **Letting people in, with some things switched off until they confirm.** Every new feature would have to say which side it's on.
- **Making invited people confirm as well.** They'd open two links from the same inbox to show the same thing.

## Consequences

- **Signing up depends on email.** If Resend is down, or over its 100 a day (#68), new people can't get in, except from an invite's
  link.
- **On staging, only addresses on its allowlist can sign up,** as nothing is sent to any others.
- **A different inbox still gets around a ban.**
- **Accounts that are never confirmed stay,** and so does the address in them. Its owner can still take it over by resetting the
  password.
