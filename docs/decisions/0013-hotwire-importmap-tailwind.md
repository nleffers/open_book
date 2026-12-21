# 0013. Turbo, Stimulus, importmap and Tailwind

- Status: Accepted
- Date: 2026-12-20
- Issue: #22

## Context

Open Book's pages are rendered on the server by Rails. Live comments (#22) are the first part that needs
the page to change without reloading, and the first JavaScript beyond small page behaviours.

## Decision

**Keep Rails 8's default front end, which the app was generated with:**

- **Turbo** for page changes and forms without full reloads, and **Turbo Streams** for live updates.
  A new comment is broadcast from a background job over Action Cable (Solid Cable on the servers, 0001).
- **Stimulus** for behaviour on a page, in small controllers in `app/javascript/controllers/`.
- **importmap** to load JavaScript straight from Rails, with no Node or bundler.
- **Tailwind** (tailwindcss-rails) for styling, built by its standalone binary.

**Live comments use two streams per chapter:** one for the writer, whose comments show who wrote them,
and one for readers, whose comments show only pseudonyms. A comment is rendered once for each, in a
background job where nobody is signed in, so the partial is told which audience it's for instead of
looking at who's signed in.

**Subscribing goes through `CommentsChannel`,** a subclass of Turbo's channel that also checks the
person can see the chapter, and that only the writer gets the writer's stream. Turbo signs stream names,
but the signatures never expire, so a reader who's been removed could otherwise keep listening.

## Alternatives considered

- **A JavaScript framework such as React, with a JSON API.** Every page would need an API and client
  code as well as its view, for a site that's mostly server-rendered text.
- **A bundler (jsbundling-rails with esbuild).** Needed for npm packages that have to be compiled. Nothing
  here needs one yet.
- **Polling for new comments instead of streams.** Slower to show up, and a request every few seconds
  from every open chapter.

## Consequences

- **Any page change that has to reach other people goes through a broadcast,** and has to be rendered
  without knowing who's looking.
- **A page that's already open keeps receiving comments** after its reader is removed or the chapter is
  hidden, until it's reloaded. The check happens when subscribing.
- **Browser specs run in headless Chrome.** Capybara 3.40.0 can't reset Chrome 158 or later, so the
  Gemfile takes Capybara from GitHub at the commit that fixes it, until a release includes it.
