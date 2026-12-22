# 0004. Rails authentication

- Status: Accepted
- Date: 2026-12-18
- Issue: #11

## Context

Open Book needs accounts: sign-up, sign-in, sign-out, and pages only a signed-in reader can see. It's
for adults only (decided Dec 16), because Lighthouse Writers Workshop, the writing community Open Book
is sized for, also runs a youth program. So signing up has to include confirming you're 18 or older,
and the app has to keep a record of when that happened.

Rails 8 ships an authentication generator (`bin/rails generate authentication`). It writes the code
into the app instead of hiding it in a gem: `User`, `Session` and `Current` models, sign-in and
password-reset controllers and views, and an `Authentication` concern that every controller
includes. It doesn't include sign-up.

Passwords are the only sign-in method, so NIST SP 800-63B-4 (July 2025) applies to them as a single
factor. It requires at least 15 characters, no rules about character types, no forced periodic
changes, and a check against a blocklist of common, expected or breached passwords, with the reason
given when a password is refused. It recommends allowing at least 64 characters.

## Decision

- **The Rails 8 authentication generator** (decided Dec 16). Open Book is one full-stack app, so plain
  same-origin cookie sessions are enough, with no CORS. Sign-up is written by hand: a
  `RegistrationsController` and its form, rate-limited like sign-in (10 attempts per 3 minutes from one
  IP address).
- **18+ confirmation:** the sign-up form has an "I'm 18 or older" box. `User` refuses to be created
  without it, and stores the time it was given in `users.adult_confirmed_at`, a column that can't be
  empty.
- **Passwords:** at least 15 characters, with no other rules. Each new password is checked against
  [Pwned Passwords](https://haveibeenpwned.com/Passwords) through the `pwned` gem, and refused if it
  appears in a known breach.
  - Only the first 5 characters of the password's SHA-1 hash leave the server. The responses are
    padded, so their size doesn't hint at which prefix was asked for.
  - The check waits at most 2 seconds to connect and 3 seconds for an answer. If Pwned Passwords
    can't be reached, the password is accepted ("failing open").
- **Production waited for #12.** Public sign-up went live on staging first, and production's deploy
  was held until password reset could send email.
- **Every page needs sign-in** unless its controller says otherwise (`allow_unauthenticated_access`).
  This is the generator's default. Sign-in, sign-up and password reset opt out. The health check at
  `/up` isn't affected, because its controller doesn't inherit from `ApplicationController`.

## Alternatives considered

- **Devise**, the long-standing authentication gem. It covers more out of the box: sign-up, email
  confirmation and account locking among them. Its code lives in the gem, so changing its behaviour
  means overriding it, and the result is harder to read in the app itself (Claude's reasoning, not confirmed).
- **The generator without sign-up.** Readers couldn't create accounts.
- **A downloaded list of common passwords** instead of Pwned Passwords. It would work offline and
  never depend on another service. The lists checked had few entries of 15 or more characters:
  NCSC's 100,000 most common passwords have 359, and two lists of a million have 5,434 and 10,908.
  So most of each list would never matter at this minimum length (Claude's reasoning, not confirmed).
- **Failing closed** (refusing sign-up while Pwned Passwords can't be reached). No breached password
  gets through, but sign-up stops whenever another service is down (Claude's reasoning, not confirmed). Failing open was
  chosen with no other reason given.

## Consequences

- All of the authentication code is in the app and can be read and changed there. Security fixes to
  it don't arrive by updating a gem: changes to the generator in later Rails versions have to be
  copied in by hand.
- The 18+ confirmation is the reader's own statement. Nothing checks it.
- Sign-up makes a request to an outside service. While Pwned Passwords is down, breached passwords
  can be chosen, and sign-up can take up to 5 seconds longer.
- Where this falls short of NIST SP 800-63B-4:
  - **Longest password:** `has_secure_password` refuses passwords over 72 bytes, bcrypt's limit,
    rather than shortening them. That's 72 characters in plain English, but fewer for characters
    that take several bytes each: as few as 18 emoji. NIST recommends allowing at least 64
    characters.
  - **Context-specific words:** NIST's blocklist examples include the service's name and the
    username. Nothing stops a password that contains "Open Book" or the reader's email address.
  - **Unicode normalization:** passwords aren't normalized (NIST recommends NFC), so the same
    password won't match if a device sends an accented letter as one character one time and as a
    letter plus an accent mark another.
- The session cookie is permanent (20 years), signed and HTTP-only, as the generator writes it. A
  session lasts until the reader signs out or the row in `sessions` is deleted; nothing expires it.
- Password reset sends email, which the app can't do yet (#12).
