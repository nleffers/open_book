# Open Book

Open Book is a web app where writers share drafts of a manuscript and get feedback from the readers
they invite. Readers comment on the passage they mean, under a pseudonym that's different for each
project.

It's for people 18 and older.

## Status

Open Book is in early development.

- **Working now:** signing up, signing in, and resetting a password by email. Writers can create
  projects, connect them as a series, and upload a Word or Scrivener manuscript that's split into chapters.
  They choose who can read each project, and which chapters. Every merge deploys to staging, then to
  production once it's approved.
- **Not built yet:** inviting readers by email, and comments. The
  [open issues](https://github.com/nleffers/open_book/issues) list what's planned.

## Built with

- **Ruby 4.0 and Rails 8.1,** as one full-stack app
- **Postgres 18** for everything stored: data, background jobs, cache and live updates, through
  Solid Queue, Solid Cache and Solid Cable
- **Hotwire** (Turbo and Stimulus) with import maps, and **Tailwind CSS**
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

`bin/setup` installs the gems, creates the databases and starts the app at http://localhost:3000.
You don't need any keys or accounts. Next time, `bin/dev` is enough to start the app.

**Email isn't sent in development.** Each one is written to `tmp/mails`, in a file named after its
recipient. Password reset links are in there.

## Tests and checks

```
bundle exec rspec
```

`bin/ci` runs everything CI does: style, security scans and the specs. It also needs
[ShellCheck](https://www.shellcheck.net).

## More

- [Decision records](docs/decisions/README.md): why things are built the way they are
- [Deploying](docs/deploying.md)
- [Secrets](docs/secrets.md)
- [Servers](docs/servers.md)
