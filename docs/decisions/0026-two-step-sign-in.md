# 0026. Two-step sign-in for staff

- Status: Accepted
- Date: 2026-12-26
- Issue: #133

## Context

Support and moderator accounts can see more than anyone else's. A moderator can find out who made a reported comment, when readers are
promised a pseudonym (record 0019). Only a password protected that.

## Decision

- **Support and moderator accounts need a code from an authenticator app,** as well as their password, every time they sign in. Nobody
  else is asked for one.
- **They set the app up the first time they sign in.** It's only saved once it's made a right code.
- **It's checked on every support and moderation page,** not only when signing in. So it also covers someone who was signed in when they
  were made staff.
- **A code works once,** and until 30 seconds after the app stops showing it. An account gets 20 tries a day.
- **If someone loses their app, it's reset from the server's console,** where these accounts are made.
- **The secret is encrypted in the database,** as chapters are (record 0005). The codes come from the `rotp` gem.

## Alternatives considered

- **Passkeys.** Better protection, because a fake site can't use one. But they need far more code, and recovering from a lost one is
  harder. They could replace the app later.
- **A code by email.** Password resets go to the same inbox, so someone who got into it would have both steps.
- **Backup codes for a lost phone.** More to build, and more to keep safe, for a few accounts that are made by hand anyway.
- **Offering it to everyone.** It wasn't asked for, and would need a way to recover without the console.

## Consequences

- **A fake site could still trick someone** into typing their password and a code.
- **Someone with a new staff account's password could set up their own app** before its owner does. So its owner should sign in as soon
  as it's made.
- **Someone who loses their app is locked out** until the console is used.
- **The errors page isn't covered.** It has a password of its own (record 0018).
