# 0002. Deploying with Kamal

- Status: Accepted
- Amended by: [0003](0003-registry-token.md) (the registry token) and [0024](0024-backups.md) (backups)
- Date: 2026-12-18
- Issue: #9

## Context

Open Book runs on two Oracle free-tier servers, staging and production: x86, 1 GB of memory each,
set up by `script/server-setup.sh` (#6). Staging and production must never share a secret (#8). The
deploys are run by one person, from an arm64 Mac, and later from CI (#10). Rails 8 generates a Kamal
config with every new app.

Kamal was decided on Dec 16 because it's the Rails 8 default. ChaosDesk builds these pieces by hand;
Open Book uses the standard tool.

## Decision

Deploy with Kamal 2, set up as follows:

- **Destinations:** staging and production are Kamal destinations (`config/deploy.staging.yml`,
  `config/deploy.production.yml`), sharing `config/deploy.yml`. `require_destination` makes every
  command name one.
- **Registry:** the image goes to GitHub's container registry, `ghcr.io/nleffers/open_book`, as a
  private package. The Mac pushes with the GitHub CLI's token, which has `write:packages`.
- **HTTPS:** `kamal-proxy` ends HTTPS with a Let's Encrypt certificate per hostname, and Rails runs
  with `assume_ssl` and `force_ssl`.
- **Postgres:** a Kamal accessory on the same server, with its port bound to 127.0.0.1 and its data
  in a directory on the server.
- **SSH:** Kamal logs in as `deploy`, with only its own key, not as root.
- **Builds:** done on the Mac, for amd64, from the last commit.
- **Secrets:** read on the Mac by `.kamal/secrets-common` and `.kamal/secrets.<destination>`
  (`docs/secrets.md`).

## Alternatives considered

- **A platform that hosts the app** (Heroku, Render, Fly.io). It would handle servers, certificates
  and Postgres, but the free Oracle servers are already set up (Claude's reasoning, not confirmed).
- **Docker Compose on each server**, run by hand. There'd be no zero-downtime deploys, health
  checks or certificate handling unless built by hand. Kamal does those (Claude's reasoning, not confirmed).
- **Capistrano**, deploying code without containers. Ruby, gems and their system libraries would
  have to be installed and kept up to date on each server (Claude's reasoning, not confirmed).
- **Registry: Kamal's local registry** (`localhost:5555`, the generated default). It needs no account
  and the image never leaves the Mac and the servers. But it's tied to the machine running the
  deploy, which makes deploying from CI (#10) harder (Claude's reasoning, not confirmed). GitHub's registry was chosen with
  no other reason given.
- **Registry: Docker Hub.** A separate account, and new repositories there are public unless set
  otherwise (Claude's reasoning, not confirmed).
- **Postgres outside Kamal:** installed on the server with apt, or a managed database. With apt,
  upgrades come with the OS, but it's set up and configured outside the repo. A managed database is
  another service and another account (Claude's reasoning, not confirmed).

## Consequences

- **Builds are slow.** They run on the Mac under emulation (arm64 building amd64). The first
  `setup` took about 5 minutes in all.
- **Uncommitted changes never deploy.** Kamal builds a clone of the last commit.
- **Deploys don't touch Postgres.** Its upgrades and backups are manual (`docs/deploying.md`, #30).
- **The machine running `bin/kamal` needs every secret it reads:** both `.key` files and a GitHub
  token with `write:packages`. CI will need its own (#10).
- **Postgres shares the server's 1 GB with the app** (measured in `docs/deploying.md`).
- **Kamal checks each server's SSH host key under its hostname,** so a rebuilt server needs its old
  key removed under both its IP and its hostname (`docs/servers.md`).
- **Production uses the same config.** It just hasn't been deployed yet.
