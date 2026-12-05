---
name: roadmap
argument-hint: [spec section or feature area]
description: Break spec sections into ROADMAP.md workstreams
---
## 0. Resolve governance root

Resolve the governance root before reading or writing governance files:

<!-- assembled:governance-root -->
1. Walk up from the current working directory to find the nearest
   ancestor directory containing SPEC.md.
2. If no ancestor contains SPEC.md, fall back to the repository root.
<!-- /assembled:governance-root -->
3. All governance file reads and writes in subsequent steps are
   relative to the governance root, not the repository root.

When the governance root is not the repository root (package-level
governance), read root SPEC.md and root ROADMAP.md as upstream
context. Root spec provides system-level architectural decisions
that inform workstream decomposition. Root roadmap provides
cross-cutting coordination context. Do not modify root files —
they are read-only context.

## Responsibility

`/roadmap` owns **ROADMAP.md** — the work queue that describes
what remains to build. It takes spec sections (from SPEC.md) and
breaks them into vertical workstream slices sized for agent
execution.

`/roadmap` does not write SPEC.md. Architecture and design
decisions are `/plan`'s job. `/roadmap` reads the spec and
translates design into actionable work.

```
/discover → REQUIREMENTS.md → /plan → SPEC.md → /roadmap → ROADMAP.md → /next
```

Each command reads upstream deliverables but writes exactly one.

## Slicing principle

Decompose into **thin vertical slices**, not horizontal layers.
Each ROADMAP section should deliver a complete path from internal
logic through to the product's user-facing surface (UI, API, CLI,
config). A vertical slice is independently deployable, testable
from the outside, and validates its spec section end-to-end. A
horizontal layer (database schema, service class, utility module)
is none of these — it ships inventory, not value.

References: Cockburn, *Crystal Clear* (2004) — walking skeleton;
Wake, "INVEST in Good Stories" (2003) — the "V" is Valuable;
Cockburn, "Elephant Carpaccio" exercise — thin vertical slicing.

## Prose style

Every governance document this command writes is held to one standard.
The scaffolded Vale style enforces the mechanical half; the rest is
judgement.

<!-- assembled:prose-style -->
**Modal verbs, in requirements.** `shall` marks a requirement, `should` a
recommendation, `may` permission (IEEE SA Standards Style Manual). That
manual deprecates `must` and `will` only *for stating requirements*; it
permits `must` for an unavoidable situation and `will` for a statement
of fact. A linter cannot tell those uses apart by their words, so a
requirement takes a form it can recognize: in REQUIREMENTS.md, state
each requirement as a list item. The scaffolded style flags `must` and
`will` in those list items as errors, and narrative, rationale and
problem statements keep IEEE's allowance.

SPEC.md is declarative and carries no modal rules. Describe what the
system does ("the hook searches the plugin cache"), not what it shall
do; obligation belongs in REQUIREMENTS.md. Prefer rephrasing to
substitution everywhere: "the adopter re-maps each header" beats "the
adopter shall re-map each header" where nothing is required.

**Omit needless words.** Cut adverbs, qualifiers and hedges — `very`,
`really`, `basically`, `simply`, `just`. One idea per sentence. Prefer
the concrete noun and the active verb: "returns null", not "may
potentially result in an empty value."

**Filler phrases fail the linter.** `it should be noted that`, `in order
to` (use "to"), `due to the fact that` (use "because"), `it is important
to note`, `at this point in time`, `for the purpose of`.

**One term per concept.** Pick one of check / verify / confirm /
validate, one of config / settings, and hold it for the whole document.
Terseness rules cannot catch synonym rotation — every one of those words
is equally short.

**Condition before command.** "If the build fails, read the log" — not
the reverse.

**No self-evident commentary.** Do not assert that something is novel,
important or interesting. If it is, the reader notices.

These rules derive from Strunk & White, *The Elements of Style* —
Rule 17, "omit needless words"; the Google Developer Documentation
Style Guide (<https://developers.google.com/style>) — tone, voice and
conciseness; Gernot Heiser, "Notes on Writing"
(<https://gernot-heiser.org/style-guide.html>) — gainful compression
and passive-voice limits; and the IEEE SA Standards Style Manual —
modal verbs.
<!-- /assembled:prose-style -->

## Roadmap format

ROADMAP.md is imperative: it describes the work remaining to close
the gap between current state and the spec's target state.
Read a roadmap as "we need to do X" — not "the system is X."
The roadmap is a work queue, not a history log. It should stay small.

Rules:

- Derive from SPEC.md. Every roadmap item traces to a spec gap.
- Un-numbered `##` sections in rank order, each carrying a
  `§road:slug` suffix (title then slug). A section's position is its
  priority, and every run that adds work ranks the whole roadmap
  (Phase 3, Ranking). The roadmap records no rank, score or date.
- When a section or workstream completes, delete it from the roadmap.
  Conventional commit messages feed release-please, which records the
  history in CHANGELOG.md. The roadmap does not duplicate that record.
  Presence in the roadmap means the work is not done.
- Workstreams are `### <Title> §road:slug` headings (suffix placement —
  title then slug) under each section. Slugs are lowercase, hyphenated,
  grep-friendly (e.g. `§road:delete-noise-tests`, `§road:extract-protocol`).
- Size each workstream to fit one agent session (~200k tokens).
  If a workstream is too large, split it.
- Blocked workstreams stay under the section they belong to, annotated
  inline ("Blocked — reason. Unblocked when condition.").
- Dependencies between workstreams are stated inline
  (e.g., `Depends on §road:extract-core`).
- Update the roadmap when work starts and when it finishes. Stale
  entries erode trust in the document.
- Lives at the governance root alongside SPEC.md.
- Workstream descriptions are one sentence stating the deliverable and
  the affected file(s), plus a `§spec:` citation. Rationale, procedures,
  constraints, and implementation detail live in the cited spec section —
  not in the roadmap. The batch agent reads SPEC.md in Phase 1;
  duplicating context in the roadmap wastes tokens and creates divergence
  risk.
- `**Verify:**` blocks remain at the section level, not per-workstream.

Reference: CNCF open source roadmap best practices;
Mozilla Open Science "Intro to Roadmapping."

## Phase 1: Check upstream

Before decomposing, assess the state of the spec. Apply
backpressure proportional to the gap.

1. Create a planning worktree. Fetch origin and start from the tip of
   the integration trunk — the repository's own default branch (do
   not hardcode `main`):

   ```sh
   trunk="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's@^origin/@@')"
   [ -z "$trunk" ] && trunk="$(gh repo view --json defaultBranchRef -q .defaultBranchRef.name 2>/dev/null)"
   [ -z "$trunk" ] && trunk=main
   ```

   For symphonize's own repository this resolves to `main`.
2. Read REQUIREMENTS.md (if present), SPEC.md, and ROADMAP.md at
   the governance root. If operating on a package, also read root
   SPEC.md as upstream architectural context.
3. **Check SPEC.md quality.**
   - **Absent:** cannot roadmap without a spec. Recommend
     `/plan` to produce spec sections. If the user insists on
     proceeding, do a lightweight inline technical discovery —
     ask about architecture, constraints, and integration surface
     — and draft minimal spec sections before writing workstreams.
   - **Thin:** flag specific gaps. Common signs:
     - Spec sections with no "why" (missing rationale)
     - Sections describing only internal plumbing (no user-facing
       behavior)
     - Missing quality attribute discussion (performance, security)
     - No alternatives considered
     Fill small gaps with targeted questions. For large gaps
     (entire features with no architecture rationale), recommend
     `/plan` for that section.
   - **Adequate:** proceed.
4. Explore the codebase to understand where workstreams land —
   affected files, existing patterns, integration points. Use
   agents to parallelize exploration where useful.

## Phase 2: Identify integration surfaces

5. **Map each spec section to a user-facing surface.** For each
   feature or capability being roadmapped, identify where it
   becomes visible to the user — UI component, API endpoint, CLI
   command, configuration surface, observable behavior change.
   If a spec section has no user-facing path, flag it: either the
   section is a horizontal concern that should be merged into a
   consuming section, or the spec is missing its surface
   description (recommend `/plan` to fix).

## Phase 3: Slice into workstreams

6. **Slice vertically.** Write workstream entries in ROADMAP.md
   under the appropriate section, or create a new section and place
   it where Ranking puts it. Each
   section represents one vertical slice through the architecture
   — from internal logic up to the user-facing surface identified
   in step 5. Follow build-dependency order within each section:
   infrastructure workstreams first, surface workstream last. The
   surface workstream is the integration point that wires
   everything beneath it into a testable feature.
   - Each section gets a `## <Title> §road:slug` heading (suffix
     placement). Each workstream gets a `### <Title> §road:slug`
     heading (suffix placement — title then slug), one sentence
     stating the deliverable and the affected file(s), a `§spec:`
     citation, and explicit dependency annotations. Rationale,
     procedures, and implementation detail live in the cited spec
     section — not in the roadmap.
   - Size to one agent session (~200k tokens).
   - Don't write sample code — the implementation team does its
     own due diligence.
7. **Every section must end with a surface workstream.** The last
   workstream in each section wires the section's plumbing into
   the product's visible surface. A section containing only
   internal layers is a horizontal slice — the orchestration
   system will build it, but the result will be dead code with no
   way to verify it meets the spec. If a section is pure
   infrastructure consumed by a later section, annotate the
   dependency explicitly and ensure the consuming section exists.
8. **Write integration test criteria per section.** After the
   surface workstream, add a `**Verify:**` block that describes
   how a reviewer exercises the feature end-to-end from the
   product's visible surface. Be concrete — name the screen, the
   endpoint, the command, and the expected outcome. Example:

   ```markdown
   **Verify:** Navigate to Settings → Notifications. Toggle
   email notifications off. Trigger an event. Confirm no email
   is sent and the in-app badge still appears.
   ```

   These criteria serve three audiences:
   - The **batch agent** uses them during Phase 5 (verify
     integration) to confirm the slice works before opening a PR.
   - The **reviewer** uses them during `/review` to know exactly
     what to validate in the UI/API/CLI.
   - The **implementation agent** uses them as acceptance tests —
     the definition of "done" for the surface workstream.

   This is acceptance-before-exploration applied at the workstream
   level: define what "working" looks like before building it.
9. **Rank the whole roadmap** by the rules under Ranking below. A
   security finding `§spec:architecture` records as reachable gets its
   own section.

### Ranking

<!-- assembled:roadmap-ranking -->
Every run that adds work to ROADMAP.md ranks the whole roadmap. Its
order is the priority: `/conduct:next` builds the first section it can
start, so the position a run leaves a section in decides when it is
built (§spec:roadmap-ranking). ROADMAP.md records no rank, score or
date.

1. **Rank the sections.** Order them by these keys, each breaking ties
   in the one before:
   1. *Dependencies.* A section follows every section it depends on.
      governance-lint fails a `Depends on` that names a workstream
      listed below its dependent.
   2. *Security.* A section that closes a security finding
      `§spec:architecture` records as reachable comes first.
   3. *Value.* Rank by the value REQUIREMENTS.md priorities give the
      section's outcome.
   4. *Unblocking.* Rank by how much later work the section unblocks.

   Ties keep their existing order, so a run that changes nothing moves
   nothing. Within a section, workstreams keep build-dependency order
   with the surface workstream last.
2. **Sweep the queue.** Read each queued workstream against the spec as
   it now stands. Retarget, merge or remove a workstream the change
   makes obsolete or wrong.
3. **List the changes in the PR body.**
   - Each reorder, retarget and removal, with its reason.
   - Each section newer work outranks, with one line on why and a
     recommendation to keep, promote or cut it.

   Cutting accepted work waits for the person. An unattended run keeps
   the section and lists it.
<!-- /assembled:roadmap-ranking -->

### Preparatory refactoring

For each section, read the debt in the code the section will change:
the recorded gaps in the project's `§spec:architecture` section, and
the entries in each checker baseline it names that fall in those
files. When any exist, add one **preparatory workstream** at the head
of the section, and make the section's first feature workstream
depend on it, so batch selection carries the paydown on the chain to
the surface. §spec:preparatory-refactoring

- Title it `### Prepare <area> §road:prepare-<slug>`. Its sentence
  names the gaps and baseline entries it closes; cite
  `§spec:debt-paydown`. The section's `**Verify:**` block gains the
  removed baseline entries and closed gaps.
- Hold only what fits one batch alongside the first feature
  workstream. Leave the rest in the ledger for the next section that
  touches the code.
- When `§spec:architecture` names no baselined checker for the
  project's language, the preparatory workstream of the first section
  installs one: the checker, its first baseline, and its CI step.
  §spec:debt-ratchet
- When closing a gap would change a contract that outside consumers
  rely on, or the gaps in the area exceed one workstream, present the
  choice to the user in plain language with a recommendation: what the
  debt makes slow or fragile, and what one more workstream costs.
  If `--unattended`, take the capped workstream and leave the rest.
- Add no preparatory workstream for code the section does not change.
  The Boy Scout Rule in the batch agent stays file-scoped; this is the
  section-scoped paydown.

## Phase 4: Review and deliver

10. **Review for vertical completeness.** Apply the walking
    skeleton test to each section: can a reviewer merge this
    section's PR and exercise the feature end-to-end from the
    product's UI/API/CLI? If not, the section is a horizontal
    slice missing its integration point. Fix it now — the
    orchestration system will not compensate for an incomplete
    decomposition.
11. **Cross-check traceability.** Every workstream should cite a
    `§spec:` target. Every spec section with status `not started`
    or `in progress` should have at least one workstream. Flag
    orphans in either direction.
12. Commit updated ROADMAP.md (at the governance root) to a branch,
    push, and open a PR whose body carries the Ranking list of reorders,
    retargets, removals and outranked sections. Review with the user
    before merging.

The task goals from the user are: $1
