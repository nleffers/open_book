# 0003. A dedicated token for the image registry

- Status: Accepted
- Date: 2026-12-18
- Issue: #9
- Amends: [0002](0002-deploying-with-kamal.md) (the registry token)

## Context

[0002](0002-deploying-with-kamal.md) had the Mac push the image to `ghcr.io` with the GitHub CLI's
token. Kamal uses one registry login for everything: on the Mac to push the image, and on each
server to pull it. It saves that login on each server, in `/home/deploy/.docker/config.json`.

After the first staging deploy, that file held the GitHub CLI's token. Its scopes included `repo`,
`delete_repo` and `admin:public_key`. Anyone who got into `deploy` on staging (which is effectively
root, through the `docker` group) could have read or deleted any repo and added SSH keys to the
GitHub account.

## Decision

- Kamal uses a classic GitHub token with only the `write:packages` scope. It's
  kept in the Mac's Keychain as `open-book-ghcr`. `.kamal/secrets-common` reads it with
  `security find-generic-password`.
- The token has no expiry date. That was kept on purpose, although GitHub recommends one.
- The GitHub CLI's token was revoked with `gh auth logout`. Staging's saved login was removed, and
  the next deploy saved the new token in its place.

## Alternatives considered

- **Keep the GitHub CLI's token.** It's convenient, with nothing new to store, but it puts the whole
  GitHub account on every server.
- **A fine-grained token**, which can be limited more precisely. GitHub's container registry only
  accepts classic tokens.
- **Kamal's local registry**, which needs no token at all. It would undo 0002's choice of
  `ghcr.io`, which CI (#10) is meant to use. Whether the local registry works from CI wasn't checked (Claude's reasoning, not confirmed).
- **A token with an expiry date,** as GitHub recommends. A copy taken from a server would stop working
  on its own, but deploys would fail at `docker login` each time it ran out, until a new token was
  made and put in the Keychain (Claude's reasoning, not confirmed).

## Consequences

- A copy taken from a server can upload and download packages, nothing else. It can't delete
  packages, read repos or change account settings.
- A copy taken from a server stays valid until the token is revoked. Replacing it is in
  `docs/secrets.md`.
- The Mac keeps one more secret, in the Keychain.
- CI (#10) will use the token GitHub Actions gives each run instead. That token can only push to a
  package that's connected to the repo, so `open_book` has to be connected first.
