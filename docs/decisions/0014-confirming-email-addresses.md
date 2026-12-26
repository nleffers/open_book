# 0014. Confirming a new email address

- Status: Accepted
- Date: 2026-12-22
- Issue: #81
- Amended by: 0022

## Context

People can now change their account's email address. It's what they sign in with, and where password resets, invites and
notifications go. If it's changed to an address with a typo, resets go to someone else's inbox, and the owner can be
locked out.

Sign-up doesn't check email addresses. An invite does, in effect: only the account with the invited address can accept
it, and only from the link in the email (0011).

## Decision

**A new address is confirmed before it's used.** It waits in `users.unconfirmed_email_address` while the app emails it a
link. The old address keeps working until then. This follows the Rails guide
[Sign Up and Settings](https://guides.rubyonrails.org/sign_up_and_settings.html).

**Asking for the change needs the current password.** So does changing the password.

**The link lasts 7 days, and works without signing in,** so it can be opened on another device. It's signed by Rails
(`generates_token_for`), like invite links. It stops working once it's used, or if a different address is asked for.

**Changing or resetting the password stops the link too.** Otherwise someone who'd learned the password could ask for a
change, and still confirm it after the owner had reset the password. The guide doesn't do this. The link holds the end of
the password's salt, the same way Rails' password reset links do.

**Opening the link changes nothing.** The page has a **Confirm** button. The guide confirms as soon as the link is
opened, but some email services open links to check them. Invites and unsubscribe links already work this way.

## Alternatives considered

- **Using the new address straight away.** Simpler: no column, email or extra page. But a typo could lock someone out
  (Claude's reasoning, not confirmed).
- **Confirming addresses at sign-up too.** Nobody asked for it, and it would add a step for every new account (Claude's
  reasoning, not confirmed).

## Consequences

- **Each change sends an email,** which counts towards Resend's 100 a day (#68). Staging only sends to its allowlist.
- **The old address isn't told** that a change was asked for or made.
- **Changing your password while an address is waiting** means asking for the link again.
- **An invite sent to the old address can't be accepted afterwards.** The writer has to invite the new one.
- **The form says when an address already has an account.** Sign-up already does.
