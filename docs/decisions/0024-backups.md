# 0024. Backups

- Status: Accepted
- Date: 2026-12-26
- Issue: #30
- Amends: [0002](0002-deploying-with-kamal.md) (backups aren't manual any more)

## Context

Each environment's only copy of its data was on its own server, a free one that Oracle may take back. Backups had to be encrypted, kept
off the server, and never include an uploaded file (record 0007).

## Decision

- **Once a day, kept for 30 days,** on staging and production.
- **The app does it,** as a Solid Queue recurring job (`lib/database_backup.rb`). `pg_dump` copies the main database, `age` encrypts it
  and the job uploads it.
- **It goes to Cloudflare R2,** with a bucket and an access key for each environment. The bucket's own rules delete backups after 30
  days, and stop anyone deleting or replacing them for the first 29.
- **It's encrypted with a key pair.** The servers have only the public half, which can't decrypt. The other half is kept away from the
  servers and from Cloudflare.
- **Restoring is done by hand.** A script restores a backup into a temporary database on a Mac and reads every chapter, so it can be
  tested without touching a server.

## Alternatives considered

- **Oracle's own storage.** It's free too, but the same account holds the servers, so losing the account would lose both.
- **A cron job on the server, or a separate backup container.** Either is one more thing to set up, update and watch. The app already
  has scheduled jobs, and already reports their errors.
- **Copying Postgres's changes all the time,** with a tool such as pgBackRest or WAL-G. It loses minutes instead of up to a day, but
  it's far more to run on a server with 1 GB of memory.
- **One password for encrypting and decrypting.** It would have to be on the server, so whoever got into the server could read every
  backup.

## Consequences

- **Up to a day of writing can be lost.**
- **Losing the backup key makes every backup useless.** So does losing an environment's credentials key, for the chapters.
- **What someone deletes stays in backups for up to 30 days,** and comes back if one of them is restored.
- **Only a whole database can be restored,** not one project.
- **If the app is down, so are its backups.** Nothing warns that one never started.
- **The image has Postgres's own packages in it,** because `pg_dump` can't be older than the server, and Debian's is.
