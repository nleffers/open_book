# Deploying

Open Book deploys with Kamal 2. A merge to `main` deploys to staging from GitHub Actions, and then
to production once it's approved ("Deploying from CI" below). The Mac can run every command too.
Staging and production are separate Kamal destinations, and every command names one with
`-d staging` or `-d production`.
[Decision record 0002](decisions/0002-deploying-with-kamal.md) explains why.

## What runs where

| Where | What |
|---|---|
| GitHub Actions | Deploys after a merge to `main`: builds the image and runs `bin/kamal` (`.github/workflows/ci.yml`) |
| The Mac | Can run any `bin/kamal` command. Reads the secrets locally (`docs/secrets.md`). |
| `ghcr.io/nleffers/open_book` | The image, in GitHub's container registry. The package is private. |
| Each server | Three containers, on a Docker network called `kamal`: `kamal-proxy`, `open_book-db` and the app |

On each server:

- **`kamal-proxy`:** listens on ports 80 and 443 and gets a Let's Encrypt certificate for the
  server's hostname. It redirects http to https, ends HTTPS and passes requests to the app. During a
  deploy it waits until the new app container answers `/up`, then switches traffic over to it.
- **The app** (`open_book-web-<version>`): Thruster on port 80 in front of Puma. Solid Queue runs
  inside Puma (`SOLID_QUEUE_IN_PUMA`), as forked processes: a supervisor, a dispatcher, a worker and a
  scheduler. Active Storage files go in the `open_book_storage` volume.
- **`open_book-db`:** Postgres 18, as a Kamal accessory. The app reaches it as `open_book-db` on the
  `kamal` network. Its port is published only on `127.0.0.1:5432`, so it can't be reached from
  outside. Its data is in `/home/deploy/open_book-db/data` on the server.

## The config files

| File | What's in it |
|---|---|
| `config/deploy.yml` | Everything staging and production share: image, registry, proxy, SSH, the Postgres accessory |
| `config/deploy.staging.yml` | Staging's server and hostname, `RAILS_ENV=staging` |
| `config/deploy.production.yml` | Production's server and hostname, `RAILS_ENV=production` |
| `.kamal/secrets-common`, `.kamal/secrets.staging`, `.kamal/secrets.production` | Where each secret comes from (`docs/secrets.md`) |

`require_destination: true` makes Kamal refuse any command without `-d`.

## Commands

| What | Command |
|---|---|
| First deploy to a new server | `bin/kamal setup -d staging` |
| Deploy | `bin/kamal deploy -d staging` |
| Follow the app's logs | `bin/kamal logs -d staging` |
| Rails console | `bin/kamal console -d staging` |
| Database console | `bin/kamal dbc -d staging` |
| See what's running | `bin/kamal details -d staging` |
| Go back to an earlier version | `bin/kamal rollback <version> -d staging` |
| Postgres's status and logs | `bin/kamal accessory details db -d staging`, `bin/kamal accessory logs db -d staging` |

Use `-d production` for production.

**Kamal builds from the last commit, not from the working folder.** It clones the repo and builds
that clone, so uncommitted changes never reach a server. Commit first. The version Kamal deploys is
the commit's ID.

`setup` does everything `deploy` does, and also starts `kamal-proxy` and the Postgres accessory.

## What a deploy does

1. Builds the image for amd64 and pushes it to `ghcr.io`. In CI the runner is x86, so the build is
   native. On the Mac (arm64) it runs under emulation, which is slower.
2. On the server: pulls the image and starts the new app container. Its entrypoint runs
   `bin/rails db:prepare`, which creates the databases if they're missing and runs migrations.
3. `kamal-proxy` checks `/up` on the new container once a second until it answers, then sends
   traffic to it and the old container is stopped. If `/up` doesn't answer before the deploy timeout,
   the deploy fails.
4. Prunes old containers and images.

The first `setup` on staging took about 5 minutes in all (Dec 18).

## Deploying from CI

The `CI` workflow (`.github/workflows/ci.yml`) has two deploy jobs. They run only on a push to
`main`, so only after a merge, never for a pull request.

1. **`deploy_staging`** runs once all four checks pass (scans, lint, tests). It builds the image,
   pushes it, and deploys it to staging: `bin/kamal deploy -d staging`.
2. **`deploy_production`** runs after staging's deploy succeeds. It waits for approval first. Approve
   it on the workflow run's page ("Review deployments"). It deploys the same image, without building
   again: `bin/kamal deploy -d production --skip-push`. The version is the commit's ID, so it's
   exactly what staging got.

Each job uses a GitHub environment of the same name. The environment holds that server's secrets
(`docs/secrets.md`), and only `main` may deploy to it. Production's secrets can't be read until the
job is approved.

**One deploy at a time.** Two things make sure of it:

- Each job is in a `concurrency` group for its environment. A deploy that's running is never
  cancelled. A newer run waits, and an even newer one takes its place in the queue, so the next
  deploy is always the latest commit.
- Kamal takes a lock on the server for every deploy. A deploy from the Mac while CI is deploying
  (or the other way round) fails straight away with "Deploy lock already in place!" and the lock's
  details. See them with `bin/kamal lock status -d staging`.

**A stuck lock.** If a deploy is killed partway, for example by cancelling the workflow run, the lock
can stay behind and every later deploy fails on it. Check nothing is deploying, then
`bin/kamal lock release -d staging`.

**Deploying from the Mac** still works, with the same commands. The Mac reads the secrets from its
own files and Keychain, and builds under emulation.

## Rolling back

Rolling back starts an earlier version again, from the image already on the server. It's run from the
Mac; there's no workflow for it. These steps were tried on staging on Dec 18: back from `7602e5f` to
`25b657f`, then forward again. Each direction took under a minute.

1. **List the versions you can go back to:**

   ```
   bin/kamal app containers -d staging
   ```

   The running container and the stopped ones are listed, each named after its version (the full
   commit ID). Only versions with a container here are available. Kamal keeps the 5 newest stopped
   ones and removes the rest when it prunes.

2. **Roll back,** giving the full commit ID:

   ```
   bin/kamal rollback <commit ID> -d staging
   ```

3. **Check it:** `bin/kamal app containers -d staging` shows that version running, and
   `curl -s -o /dev/null -w "%{http_code}\n" https://staging-open-book.nleffers.dev/up` prints `200`.

4. **Go forward again** once the problem is fixed: merge the fix, and CI deploys it. To return to the
   newer version without a new commit, run `rollback` again with its commit ID.

What a rollback does:

- **No build, no pull, no registry login.** It uses the image that's still on the server.
- It renames that version's stopped container (adding `_replaced_` and a random suffix) and starts a
  new container from the same image.
- **It uses today's settings, not the old version's.** It uploads the current env file, with the
  current secrets, so the old code runs with the current configuration.
- kamal-proxy checks `/up` and switches traffic, as in a deploy, and the version that was running is
  stopped.

Watch out for:

- **Migrations aren't undone.** If the bad version changed the database in a way the old code can't
  handle, rolling back won't fix it. Reverse the migration first, or fix forward with a new commit.
- **The next merge to `main` deploys again,** replacing the rollback. Hold merges until the fix is
  ready.
- **Production** works the same way, with `-d production`. It hasn't been rolled back yet.

## Postgres

Deploys don't touch accessories. Postgres keeps running, with its data, across app deploys.

- **Databases:** `db:prepare` creates five per environment: `open_book_staging` (primary), plus
  `_cache`, `_queue`, `_cable` and `_errors`. The `open_book` database is one the Postgres image creates by
  default, named after its user. It's unused.
- **The user:** `open_book` is Postgres's superuser, inside that container. That's what lets
  `db:prepare` create the databases.
- **The password:** set from `POSTGRES_PASSWORD` only when the data directory is first created.
  `docs/secrets.md` covers changing it.
- **Upgrades are manual.** For a minor upgrade within 18, `bin/kamal accessory reboot db -d staging`
  pulls `postgres:18` again and replaces the container, keeping the data. The app loses its database
  while that happens. A major upgrade (18 to 19) can't just change the image: the data has to be
  moved to the new version, for example by dumping and restoring it.
- **Backups** are made every day by the app. `docs/backups.md` covers them, and how to restore one.

## Support and moderator accounts

There's no page for making one. Open a console (`bin/kamal console -d staging`), and change an existing account:

```ruby
User.find_by!(email_address: "someone@example.com").update!(moderator: true)   # or support: true
```

The next time they sign in, they set up an authenticator app ([decision record 0026](decisions/0026-two-step-sign-in.md)). Have them do
it straight away: until then, the password is all it takes.

**If someone loses their app,** make sure it's really them, then reset it. They're signed out everywhere, and set up a new one the next
time they sign in:

```ruby
User.find_by!(email_address: "someone@example.com").reset_second_step
```

## Monitoring

[Decision record 0018](decisions/0018-error-and-uptime-monitoring.md) has the reasons.

- **Errors** are at `/solid_errors` on each site. The username, the password and the address the emails go to are under
  `solid_errors` in each environment's credentials (`docs/secrets.md`).
- **To send a test error,** open a console (`bin/kamal console -d staging`) and run
  `Rails.error.report(RuntimeError.new("Test"), handled: false)`. Then mark it as resolved, or the next test won't send an email.
- **UptimeRobot** has four HTTP checks, made by hand in its dashboard: `/up` and `/up/database`, on staging and on production.

## SSH host keys

Kamal connects to each server by its hostname, and checks the server's SSH host key against
`~/.ssh/known_hosts` under that hostname. The keys were first accepted under each server's IP
address (`docs/servers.md`). To add them under the hostname, compare first and add only keys that
match:

```
ssh-keygen -l -F <reserved IP>
ssh-keyscan staging-open-book.nleffers.dev | ssh-keygen -lf -
```

If every fingerprint in the second list appears in the first, add them:

```
ssh-keyscan staging-open-book.nleffers.dev 2>/dev/null | grep -v '^#' >> ~/.ssh/known_hosts
```

If they don't match, stop: something other than the server answered.

## Memory

Measured on staging on Dec 18, a minute after the first deploy, with no traffic:

| | Memory |
|---|---|
| The server (952 MB total) | 554 MB used, 398 MB available, 138 MB of the 2 GB swap in use |
| App container | 249 MB |
| `open_book-db` (Postgres) | 64 MB |
| `kamal-proxy` | 10 MB |

Inside the app container, each process's resident memory: Puma 72 MB, the Solid Queue supervisor 74 MB,
dispatcher 88 MB, worker 86 MB, scheduler 83 MB, Thruster 8 MB. These add up to more than the
container's 249 MB, because forked processes share memory with Puma and each process's figure
counts the shared part.

Measure again once the app does real work, especially document conversion.
