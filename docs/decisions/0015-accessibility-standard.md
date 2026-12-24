# 0015. Accessibility standard

- Status: Accepted
- Date: 2026-12-24
- Issue: #86

## Context

Open Book had no accessibility standard to check pages against. #86 needed one, to say what counts as done.

## Decision

**Every page meets WCAG 2.2 at level AA.** It's the latest version, W3C encourages using the latest, and a page that meets it
also meets 2.1 and 2.0.

**`axe-core-rspec` checks every page in the specs,** in light and dark, against the rules for A and AA and axe's own advice.

## Alternatives considered

- **WCAG 2.1 AA.** An older version of the same standard, which 2.2 already covers.
- **Level AAA.** Stricter than is usual for a whole site (Claude's reasoning, not confirmed).

## Consequences

- **A new page has to be added to `spec/system/accessibility_spec.rb`,** or nothing checks it.
- **Axe only finds some problems,** such as missing labels and low contrast. Using a page with only the keyboard, or with a screen
  reader, still has to be tried by hand.
