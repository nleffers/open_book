# 0001. Postgres with Solid Queue, Cache and Cable

- Status: Accepted
- Date: 2026-12-18
- Issue: #9

## Context

Open Book needs a database, background jobs (document conversion, which has to run one job at a
time), a cache, and Action Cable for Turbo Streams. Each environment runs on one server with 1 GB of
memory and 2 GB of swap, on Oracle's free tier, and one person runs it.

Rails 8 provides Solid Queue, Solid Cache and Solid Cable. They keep jobs, cache entries and cable
messages in database tables, so no separate service like Redis is needed.

Postgres with the three Solid libraries was decided on Dec 16, to match ChaosDesk, and the app was
generated with Postgres. All three Solid libraries ship with Rails 8.

## Decision

- **Postgres 18 for everything.** Per environment there are four databases in the same Postgres:
  primary, cache, queue and cable (`config/database.yml`).
- **Solid Queue runs inside Puma** (`SOLID_QUEUE_IN_PUMA`, the generated default). Puma forks Solid
  Queue's supervisor, which forks a dispatcher, a worker and a scheduler. There's no separate
  container for jobs.

## Alternatives considered

- **SQLite, the Rails 8 default.** Lighter: there'd be no Postgres container (64 MB measured on
  staging), just files on a volume. Postgres runs as its own server, which is the usual setup for
  Rails in production, and its tools (`pg_dump`, `psql`) work the same everywhere (Claude's reasoning, not confirmed).
- **Redis with Sidekiq for jobs, and Redis for the cache and Action Cable.** A second service to
  run, upgrade and fit into 1 GB, and Redis keeps its data in memory. The Solid libraries keep all
  of it in Postgres instead (Claude's reasoning, not confirmed).
- **Solid Queue in its own container**, a `job` role running `bin/jobs`. That keeps jobs from
  sharing a process tree with the web server, but boots a second copy of Rails, which costs memory
  the server is short of. Rails' generated config says to split jobs out once there's more than one
  server (Claude's reasoning, not confirmed).

## Consequences

- One Postgres holds everything, so if it's down, the app, jobs, cache and Action Cable are all
  down.
- Jobs share the server's CPU and memory with web requests. A heavy document conversion slows the
  web side. Measure memory again once conversion exists (`docs/deploying.md`).
- Solid Queue in Puma is four processes (measured on staging: 74 to 88 MB each, partly shared with
  Puma).
- "One conversion at a time" is set on the job or its queue, not by where Solid Queue runs. That
  comes with the conversion work.
- Moving jobs out later means setting `SOLID_QUEUE_IN_PUMA` to false and adding a `job` role in
  `config/deploy.yml`.
- Only the primary database holds data worth backing up. The cache, queue and cable databases can be
  recreated empty (#30).
