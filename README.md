# Open Book

Open Book is a web app where writers share drafts of a manuscript and get feedback from the readers
they invite. Readers comment on the passage they mean, under a pseudonym that's different for each
project.

It's for people 18 and older.

**Try it:** [open-book.nleffers.dev](https://open-book.nleffers.dev). "Try the demo" on the sign-in page opens a
writer's account with a project already in it, without signing up. The demo can't change anything.

![A chapter with a passage's comments open](docs/images/chapter.png)

## What it does

- **Writers** upload a manuscript, from Word or straight from a Scrivener project, including the earlier drafts in its
  snapshots, or paste one in with its formatting. It's split into chapters, or into the acts, scenes, pages or poems of
  other kinds of writing. An upload starts a new draft or adds to the latest one, and each draft has notes for readers
  about what changed. They invite readers by email and choose which chapters readers can see, then tell readers when
  there's more. Each draft has a page of its readers' comments, and writers hear about unread ones in the app and by
  email.
- **Readers** select a passage and comment on it, under a pseudonym that's different for each project. They agree or
  disagree with other readers' comments. They hear about new drafts and chapters in the app and by email, and each draft marks
  the chapters that are new or updated since the last one. Chapters have a copy guard and a watermark with the reader's
  pseudonym.
- **Open Mic:** a writer can share a chapter with everyone on Open Book, under their pen name or as Anonymous.
- **Support** can help with a problem someone reports. To see what's in someone's account, support has to ask, and the
  person allows it for 24 hours.
- **Moderators** see the comments people report. They can delete one, ban whoever made it from the project or from Open Book,
  and find out who it was, which is logged each time. A project's writer can ban people from it too, and anyone banned can
  appeal once.

| A project | A draft |
|---|---|
| ![A project's drafts and readers](docs/images/project.png) | ![A draft's chapters and notes](docs/images/draft.png) |

## Built with

- **Ruby 4.0 and Rails 8.1,** as one full-stack app
- **Postgres 18** for everything stored: data, background jobs, cache and live updates, through
  Solid Queue, Solid Cache and Solid Cable
- **Hotwire** (Turbo and Stimulus) with import maps, and **Tailwind CSS**
- **ViewComponent** for the reusable pieces of a page
- **Kamal** for deploys, run from GitHub Actions
- **RSpec** for tests

## Run it on your machine

You need:

- Ruby, in the version named in `.ruby-version`
- Docker, which runs Postgres
- [Pandoc](https://pandoc.org/installing.html), which converts manuscripts (`brew install pandoc` on a Mac)

Then:

```
git clone https://github.com/nleffers/open_book.git
cd open_book
docker compose up -d --wait
bin/setup
```

`bin/setup` installs the gems, creates the databases, loads the demo from `db/seeds.rb` and starts the app at
http://localhost:3000. "Try the demo" on the sign-in page works there too.
You don't need any keys or accounts. Next time, `bin/dev` is enough to start the app.

**Email isn't sent in development.** Each one is written to `tmp/mails`, in a file named after its
recipient. After signing up, the link to confirm your address is in there, and so are password reset links.

## Tests and checks

```
bundle exec rspec
```

The specs for backups need [`age`](https://age-encryption.org), and `pg_dump` and `pg_restore` from Postgres 18.

`bin/ci` runs everything CI does: style, security scans and the specs. It also needs
[ShellCheck](https://www.shellcheck.net).

## How it fits together

```mermaid
flowchart LR
  browser[Browser] -->|HTTPS| proxy[kamal-proxy]
  proxy --> puma[Rails in Puma<br/>with Solid Queue]
  puma --> pandoc[Pandoc<br/>converts uploads]
  puma --> pg[(Postgres 18<br/>app, queue, cache, cable)]
  puma -->|SMTP| resend[Resend<br/>email]
  puma -->|daily, encrypted| r2[Cloudflare R2<br/>backups]
  puma -->|first 5 characters<br/>of a hash| hibp[Pwned Passwords]
  puma -. Action Cable .-> browser
  gha[GitHub Actions] -->|image| ghcr[GitHub Container Registry]
  gha -->|kamal deploy| proxy
```

One server per environment runs the app and Postgres, in Docker, with Kamal. Background jobs (converting uploads,
sending email, live updates) run inside the app's Puma process. Every merge to `main` deploys to staging, and to
production once it's approved.

## Decision records

Why things are built the way they are:

- [0001. Postgres with Solid Queue, Cache and Cable](docs/decisions/0001-postgres-and-solid.md)
- [0002. Deploying with Kamal](docs/decisions/0002-deploying-with-kamal.md)
- [0003. A dedicated token for the image registry](docs/decisions/0003-registry-token.md)
- [0004. Rails authentication](docs/decisions/0004-rails-authentication.md)
- [0005. Chapter storage: encrypted, compressed and immutable](docs/decisions/0005-chapter-storage.md)
- [0006. Reader anonymity: pseudonyms per project](docs/decisions/0006-reader-anonymity.md)
- [0007. Pandoc for converting manuscripts](docs/decisions/0007-pandoc-conversion.md)
- [0008. Sanitizing converted HTML](docs/decisions/0008-sanitizing-html.md)
- [0009. Splitting a manuscript into chapters](docs/decisions/0009-splitting-chapters.md)
- [0010. Importing Scrivener projects](docs/decisions/0010-importing-scrivener.md)
- [0011. Inviting readers by email](docs/decisions/0011-reader-invites.md)
- [0012. Comment anchoring](docs/decisions/0012-comment-anchoring.md)
- [0013. Turbo, Stimulus, importmap and Tailwind](docs/decisions/0013-hotwire-importmap-tailwind.md)
- [0014. Confirming a new email address](docs/decisions/0014-confirming-email-addresses.md)
- [0015. Accessibility standard](docs/decisions/0015-accessibility-standard.md)
- [0016. Matching chapters between drafts](docs/decisions/0016-matching-chapters.md)
- [0017. Other forms of writing](docs/decisions/0017-other-forms-of-writing.md)
- [0018. Error and uptime monitoring](docs/decisions/0018-error-and-uptime-monitoring.md)
- [0019. Reports and moderators](docs/decisions/0019-reports-and-moderators.md)
- [0020. Banning someone from a project](docs/decisions/0020-banning-from-a-project.md)
- [0021. Banning someone from the whole app](docs/decisions/0021-banning-from-the-app.md)
- [0022. Confirming email addresses at sign-up](docs/decisions/0022-confirming-addresses-at-sign-up.md)
- [0023. Trying emails again](docs/decisions/0023-retrying-emails.md)
- [0024. Backups](docs/decisions/0024-backups.md)
- [0025. Limiting one person's emails](docs/decisions/0025-limiting-emails.md)
- [0026. Two-step sign-in for staff](docs/decisions/0026-two-step-sign-in.md)
- [0027. Expiring sign-ins](docs/decisions/0027-expiring-sign-ins.md)
- [0028. ViewComponent for the pieces of a page](docs/decisions/0028-view-components.md)

## More

- [Deploying](docs/deploying.md)
- [Backups](docs/backups.md)
- [Secrets](docs/secrets.md)
- [Servers](docs/servers.md)
- [Open issues](https://github.com/nleffers/open_book/issues): what's planned
