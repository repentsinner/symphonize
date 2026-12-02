---
name: review
argument-hint: [PR number or URL]
description: Review a PR for correctness and taste — summarize changes and guide verification against the roadmap criteria
---

## Responsibility

`/compose:review` is the taste half of PR review: it answers "are
we building the right thing." It summarizes a PR from `/conduct:next`
or `/conduct:orchestrate`, maps it back to the spec sections it
implements, and guides the user through verifying the change against
the `**Verify:**` criteria `/compose:roadmap` wrote.

The integration/merge half — conflict resolution, rebasing, checking
out the branch for testing — lives in `/conduct:review`. Run the
conduct half to land the branch; run this half to judge whether the
change is correct and worth landing.

```
/conduct:next → PR → /compose:review (taste) + /conduct:review (merge) → merge → /conduct:clean
```

## Steps

1. **Identify the PR.** If `$1` is provided, use it (number or
   URL). Otherwise, list open PRs (`gh pr list --state open
   --author @me`) and ask the user which one to review.

2. **Summarize changes.** Read the PR diff and provide a concise
   summary:
   - What spec sections does this PR implement?
   - What files changed and why?
   - What's new vs. what's modified?
   - Any architectural decisions or tradeoffs made?
   - Does the change hold the architecture baseline (see
     "Architecture baseline" below) and the project's
     `§spec:architecture` section? Flag I/O inside domain logic,
     untyped data crossing a port, state held at module level, and
     derived state stored beside its source. Each violation is a
     finding for the user, with the file and line.

3. **Extract verification criteria.** Read ROADMAP.md (from the
   PR branch) for `**Verify:**` blocks in the relevant sections.
   If verification criteria exist, present them as a checklist
   for the user. If they don't exist, infer integration test
   paths from the PR changes:
   - What user-facing surfaces were added or changed?
   - What should the user exercise end-to-end?
   - What regressions should the user watch for?

4. **Guide testing.** Present the verification checklist and help
   the user work through it:
   - Build/start the application if needed
   - Point the user to the specific screens, endpoints, or
     commands to test
   - Describe expected behavior for each check
   - Flag anything the PR changes that could affect existing
     functionality

5. **Report results.** After the user completes testing:
   - If everything passes: recommend merge, note any follow-up
     items
   - If issues found: help diagnose, suggest fixes, or flag for
     the implementation agent

## Architecture baseline

<!-- assembled:architecture-baseline -->
The architecture baseline applies to every project from its first
commit, whatever its expected size. Each rule costs a few lines when
code is written and a refactor when it is retrofitted, so none of them
waits for a scaling trigger.

1. **Functional core, imperative shell.** Domain logic is pure
   functions over domain types. I/O, time, randomness, and process
   state live in a thin shell that calls the core.
2. **Ports at every I/O boundary.** The core reaches hardware, the
   network, a database, the filesystem, the clock, or a vendor SDK
   through an interface it owns. An adapter implements the interface,
   and tests substitute a fake adapter.
3. **Typed domain models.** Each domain concept has a named type
   (record, dataclass, struct). Untyped maps, tuples, and raw wire
   strings stop at the adapter.
4. **One composition root.** The entry point constructs every
   dependency and passes it in. Modules hold no mutable state at
   import time, and code reaches no singleton through an import.
5. **One source of truth per fact.** Derived values are computed from
   source state, memoized where the computation is expensive. A copy
   of derived state kept in sync by hand is a defect.
6. **Dependencies point inward.** Adapters and entry points import the
   core; the core imports neither. Where the language has a dependency
   checker (import-linter for Python, dependency-cruiser for
   TypeScript), a contract in CI enforces the direction.

The baseline is a floor. Bounded contexts, aggregates, domain events,
CQRS, and event sourcing sit above it: adopt one only when a spec
section names the constraint that requires it.

A port at an I/O boundary, a domain type, and a composition root are
baseline structure, so "no speculative abstraction" does not remove
them. An interface with one implementation and no I/O behind it is
still speculative.
<!-- /assembled:architecture-baseline -->

## What /compose:review does NOT do

- Does not resolve conflicts, rebase, or check out the branch —
  that's `/conduct:review`'s integration/merge half
- Does not approve or merge the PR — that's the user's decision
- Does not run automated tests — CI handles that
- Does not modify code — if fixes are needed, the user decides
  whether to fix inline or send back to `/conduct:next`

The PR to review is: $1
