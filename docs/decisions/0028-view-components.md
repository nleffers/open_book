# 0028. ViewComponent for the pieces of a page

- Status: Accepted
- Date: 2026-12-27
- Issue: #146

## Context

The reusable pieces of Open Book's pages were partials. Most only show what they're given, but some make decisions. The comment was the
clearest: it has different buttons for the writer, for whoever wrote it, for other readers, and in a live update that goes to everyone.
That logic was in the template, and could only be tested by requesting a whole page.

## Decision

- **A reusable piece of a page is a [ViewComponent](https://viewcomponent.org):** a Ruby class with its own template and spec.
- **The only partials left are forms, parts of forms, and Kaminari's.** Rails' generators make `_form` partials, and Kaminari's belong to
  the gem.
- **It replaces the old rule instead of adding to it,** so there's one answer to where a piece of a page goes. ViewComponent's own advice
  is to use components in place of partials.
- **The partials are replaced in three parts,** starting with comments. Until the last one is merged, the app has some of each.

## Alternatives considered

- **Keeping partials.** Since Rails 7.1 they can say what they're passed, which covers part of what a component does. They have nowhere of
  their own for logic, and rendering one in a spec isn't as simple.
- **Components only for the pieces that make decisions.** The comment would have been a component that renders eight partials, and every
  new piece would start with choosing between the two.

## Consequences

- **Each case can be tested without a page,** in milliseconds.
- **A live update that's rendered in a job needs `render_later`,** and its component has to include `ViewComponent::Serializable`. A plain
  `new` raises an error when the job is queued.
- **Turbo's own helpers need `helpers.` in front of them** inside a component, and the app's helpers have to be included.
- **Comments render faster.** On Nick's Mac, a chapter with 250 went from 74 to 52 ms for the writer, and from 77 to 56 ms for a reader.
- **It's one more gem to keep up to date.** Its maintainers call it feature-complete, with long-term support.
