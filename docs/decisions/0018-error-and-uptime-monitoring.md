# 0018. Error and uptime monitoring

- Status: Accepted
- Date: 2026-12-25
- Issue: #85

## Context

If something broke on staging or production, nobody was told. Errors were only in the server's log, and a site that was down
stayed that way until someone tried to use it. Whatever tells us had to be free, and each server has only 1 GB of memory.

## Decision

**Solid Errors saves errors, and emails about them.** It's a gem that listens to Rails' own error reports, which cover requests
and background jobs, including emails that couldn't be sent. Errors are saved in their own Postgres database, and shown at
`/solid_errors` behind a username and password.

- **One email for each new error,** and one if it comes back after it was marked as resolved. Resend's free plan sends 100 a day,
  so an error that keeps happening can't use them up.
- **The page is only there if a password is set.** The gem would leave it open to anyone.
- **Only the first line of a database error is kept.** When Postgres refuses a row, the lines after it quote the whole row, such as
  someone's email address and password hash. Form contents and job arguments aren't saved, which is the gem's default.
- **On staging and production only.** It's turned off in development and in specs.

**UptimeRobot checks both sites from outside,** every 5 minutes, at two addresses:

- **`/up`** is Rails' own page. It says that the app is running, and never touches the database.
- **`/up/database`** is ours, and runs one query. If Postgres is down, errors can't be saved or emailed either, so this is the only
  thing that would say so.

Kamal still uses `/up` to decide whether a deploy worked.

### What it was tried on

A copy of the app with its own temporary database: a broken request, a conversion that failed, a row Postgres refused, a mail
server that was down, and Postgres cut off. With Postgres cut off, `/up` still answered 200 and `/up/database` didn't.

## Alternatives considered

- **Sentry, Honeybadger or Rollbar.** Each has a free plan, but error details would leave our servers.
- **exception_notification.** It only emails, and doesn't cover Solid Queue's jobs by itself.
- **A small error class of our own.** It would send an email for every error, unless we also wrote the grouping.
- **Self-hosted Sentry, GlitchTip or Bugsink.** They'd need memory we don't have, or go down along with the app.
- **Checking the sites from GitHub Actions.** Scheduled runs can be late or skipped.

## Consequences

- **An error message can still quote something,** because it's saved as it is, apart from database errors.
- **Problems the app handles aren't reported,** such as a file that's damaged or too big. The writer is told instead.
- **Errors in the browser's JavaScript aren't reported.**
- **If Resend is down, nothing is emailed.** The errors are still on the page.
- **UptimeRobot's checks are set up by hand,** in its own dashboard (`docs/deploying.md`).
