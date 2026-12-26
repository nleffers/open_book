# 0011. Inviting readers by email

- Status: Accepted
- Date: 2026-12-20
- Issue: #21
- Amends: 0006
- Amended by: 0020, 0022

## Context

Until now, a writer added a reader by typing the email address of an existing account, and the reader had access
straight away. They weren't asked, and someone without an account couldn't be added at all.

## Decision

**Readers are invited, not added.** The writer enters an email address, and the app emails a link. The person gets
access when they accept.

**Someone with an account sees the invite in the app too** (#94). The bell counts it, and it's listed with their
notifications, where they can accept or decline it. Declining deletes it, the same as cancelling.

**Only the account with that address can accept.** Someone without an account signs up with it. Sign-up doesn't
check email addresses, so the link in the email is what shows the person can read that inbox. A forwarded link is
no use to anyone else.

**Links last 7 days.** They're signed by Rails (`generates_token_for`), the same way as password reset links, so
nothing secret is stored. Accepting, declining or cancelling an invite deletes it, which stops its link working. Inviting the
same address again sends a new link.

**Opening the link accepts nothing.** Some email services open the links in a message to check them, so accepting
is a button.

**The email never shows the writer's address.** It says who invited them by the writer's pen name, or their name
if they have no pen name. (Until #27 it used the project's pen name, or "A writer".)

**Changes to 0006:**

- Readers are asked before they're added.
- The form no longer shows the writer whether an email address has an account. The invite page shows the person
  invited whether to sign in or sign up, which only tells them about their own address.

## Alternatives considered

- **Letting anyone with the link accept.** Easier for someone who'd rather use another address, but a forwarded
  link would give a stranger access (Claude's reasoning, not confirmed).
- **Storing a random code for each invite.** It works the same, but it's a secret in the database, and Rails'
  signed links already expire by themselves (Claude's reasoning, not confirmed).

## Consequences

- **The emailed link is no longer the only way in** (#94), so accepting an invite in the app doesn't show that the person
  can read that inbox.
- **The demo doesn't show invites.** Everyone who tries it shares one account, so any writer could put a title in front of
  them.
- **Someone who wants to use a different address** has to ask the writer to invite that one.
- **Each invite is an email.** Staging only sends to addresses on its allowlist, and Resend's free plan allows 100
  emails a day. The writer can send 10 invites every 3 minutes.
- **An invite cancelled before its email goes out** makes that email's job fail, and the email isn't sent.
