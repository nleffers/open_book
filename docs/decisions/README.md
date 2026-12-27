# Decision records

Each record explains one decision: what the problem was, what was chosen, what else was considered,
and what the choice costs. They're written right after the work they describe.

## Records

| No. | Decision | Status |
|---|---|---|
| [0001](0001-postgres-and-solid.md) | Postgres with Solid Queue, Cache and Cable | Accepted |
| [0002](0002-deploying-with-kamal.md) | Deploying with Kamal | Accepted, amended by 0003 and 0024 |
| [0003](0003-registry-token.md) | A dedicated token for the image registry | Accepted |
| [0004](0004-rails-authentication.md) | Rails authentication | Accepted |
| [0005](0005-chapter-storage.md) | Chapter storage: encrypted, compressed and immutable | Accepted |
| [0006](0006-reader-anonymity.md) | Reader anonymity: pseudonyms per project | Accepted, amended by 0011, 0019 and 0020 |
| [0007](0007-pandoc-conversion.md) | Pandoc for converting manuscripts | Accepted, amended by 0009 |
| [0008](0008-sanitizing-html.md) | Sanitizing converted HTML | Accepted, amended by 0009 |
| [0009](0009-splitting-chapters.md) | Splitting a manuscript into chapters | Accepted |
| [0010](0010-importing-scrivener.md) | Importing Scrivener projects | Accepted |
| [0011](0011-reader-invites.md) | Inviting readers by email | Accepted, amended by 0020 and 0022 |
| [0012](0012-comment-anchoring.md) | Comment anchoring | Accepted |
| [0013](0013-hotwire-importmap-tailwind.md) | Turbo, Stimulus, importmap and Tailwind | Accepted |
| [0014](0014-confirming-email-addresses.md) | Confirming a new email address | Accepted, amended by 0022 |
| [0015](0015-accessibility-standard.md) | Accessibility standard | Accepted |
| [0016](0016-matching-chapters.md) | Matching chapters between drafts | Accepted |
| [0017](0017-other-forms-of-writing.md) | Other forms of writing | Accepted |
| [0018](0018-error-and-uptime-monitoring.md) | Error and uptime monitoring | Accepted |
| [0019](0019-reports-and-moderators.md) | Reports and moderators | Accepted |
| [0020](0020-banning-from-a-project.md) | Banning someone from a project | Accepted |
| [0021](0021-banning-from-the-app.md) | Banning someone from the whole app | Accepted |
| [0022](0022-confirming-addresses-at-sign-up.md) | Confirming email addresses at sign-up | Accepted |
| [0023](0023-retrying-emails.md) | Trying emails again | Accepted |
| [0024](0024-backups.md) | Backups | Accepted |
| [0025](0025-limiting-emails.md) | Limiting one person's emails | Accepted |
| [0026](0026-two-step-sign-in.md) | Two-step sign-in for staff | Accepted |
| [0027](0027-expiring-sign-ins.md) | Expiring sign-ins | Accepted |

## Format

The format is Michael Nygard's architecture decision record, with one section added:
**Alternatives considered**, so each record answers "why not X?".

- Files live in `docs/decisions/`, named `NNNN-short-title.md`.
- Numbers go up in the order records are written and are never reused.
- A record that's replaced stays where it is: its status changes to "Superseded by NNNN", and the new
  record links back to it.
- A record that's changed in part also stays as it is. The new record says "Amends: NNNN", and the
  old one gets an "Amended by: NNNN" line under its status.

```markdown
# NNNN. Title

- Status: Proposed | Accepted | Superseded by NNNN
- Date: YYYY-MM-DD
- Issue: #N
- Amends: NNNN            (only when it changes part of an earlier record)

## Context
The problem and the limits the answer had to fit.

## Decision
What was chosen, in a few sentences.

## Alternatives considered
Each real option, and why it lost.

## Consequences
What this makes easier, what it makes harder, and what now has to be done by hand.
```
