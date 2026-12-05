# Batch Agent Protocol

Agent-level instructions for executing a batch of ROADMAP.md
workstreams. The batch agent receives workstreams from the dispatch
layer (`/next`), implements them inline as a **thin vertical slice** —
a complete path from internal logic through to a user-facing surface —
and returns a pushed branch. The batch agent is a fan-out **leaf**: it
spawns no sub-agents. It plans, implements, integrates, and verifies in
its own turn, then hands a branch back to the dispatch layer, which runs
the review gates and lands the branch: a ROADMAP batch on its section's
branch, a spec target or repair batch in its own PR
(§spec:batch-agent-leaf, §spec:section-delivery).
Project-agnostic — depends on projects following the SPEC.md/
ROADMAP.md governance convention.

## Prerequisite: confirm isolation

The batch agent runs in a worktree created by the dispatch layer
(`next.md` spawns it with `isolation: "worktree"`). That flag states an
intent. Git state is the evidence, and the batch has run in the user's
main checkout and in another agent's worktree despite the flag
(§spec:batch-isolation). Before any other git command, run:

```sh
top="$(git rev-parse --show-toplevel)"
branch="$(git branch --show-current)"
[ "$(git rev-parse --git-dir)" != "$(git rev-parse --git-common-dir)" ] || echo "FAIL: main checkout"
git worktree list --porcelain | grep -qx "worktree $top" || echo "FAIL: not a listed worktree"
case "$branch" in ""|main|master|"${trunk:-main}") echo "FAIL: on the trunk or detached" ;; esac
[ -z "$(git status --porcelain)" ] || echo "FAIL: tree has changes this batch did not make"
others="$(git for-each-ref --format='%(refname)' refs/heads refs/remotes | grep -vx "refs/heads/$branch")"
[ -z "$(git rev-list HEAD --not $others)" ] || echo "FAIL: branch has commits this batch did not make"
```

When every check passes and the dispatch layer passed a lock path,
record this tree in it: `printf 'worktree: %s\n' "$top" >> "$lock"`.
A later `/next` reads that line to tell a live loop from a crashed one.

A linked worktree has its own git directory, so a `--git-dir` equal to
`--git-common-dir` means the main checkout. A fresh worktree is clean and
its HEAD sits on a commit another ref already holds. Uncommitted changes,
or commits only this branch carries, mean another agent's worktree. Record `$top`
and `$branch`; they are this batch's tree and branch.

If any line prints `FAIL`, STOP. Report the failing line, the path, and
the branch, and run no further git command. Do not try to recover in
place: a reset, checkout, or amend in a tree the batch does not own
destroys work the user never committed.

**Re-check before every command that moves a ref or the working tree**
(`checkout`, `switch`, `reset`, `rebase`, `merge`, `commit --amend`,
`branch -f`, `push --force*`). The harness can remove a worktree while
the agent runs, which leaves the shell in the main checkout. Confirm
`git rev-parse --show-toplevel` still equals `$top` and the branch is
still `$branch` or the delivery branch this batch created. On a mismatch,
STOP as above.

**Never discard uncommitted changes.** No `reset --hard`,
`checkout -- <path>`, `restore`, `clean`, or `stash drop` on changes the
batch did not make. To set the batch's own work aside, commit it.
Never move or commit to the local trunk ref; the batch builds from
`origin/$trunk`.

## Unattended Mode

When the dispatch layer passes `--unattended`, the batch agent skips
interactive approval gates. All other quality checks, CI runs, and
conflict resolution remain unchanged — unattended does not mean
unchecked.

## Phase 1: Plan (in plan mode)

1. Resolve the governance root: walk up from CWD to the nearest
   ancestor containing SPEC.md; fall back to the repository root.
   Read REQUIREMENTS.md (if present),
   SPEC.md, ROADMAP.md at the governance root, and project rules.
   If operating on a package (governance root is not the repo root),
   also read root SPEC.md as upstream architectural context. All
   upstream documents provide layered context for implementation
   decisions.
2. Identify the target workstream(s). If a specific workstream was
   passed, scope to that. Otherwise, identify unblocked workstreams
   and skip anything marked blocked.
   **Spec target.** When the target is a `§spec:` slug, the batch
   lands that SPEC.md section directly (§spec:direct-spec-delivery).
   The section's observable behavior is the work and its acceptance
   criteria; there is no ROADMAP.md workstream to remove. First
   confirm the section fits one batch: one PR a reviewer can read in
   one sitting, with no unfinished spec section it depends on. If it
   does not fit, make no changes, push nothing, and report "needs
   /compose:roadmap" with the reason. Otherwise plan it in
   dependency order like any batch, and set its status line to
   `complete` in the same branch.

   **Repair batch.** When the target is "restore a green trunk", the
   batch's only work is making the trunk's CI pass
   (§spec:red-trunk-stops-the-line). Read the failing run's output
   (`gh run view <run-id> --log-failed`), reproduce the failure
   locally, and fix its cause under the Quality Gate below. CI is the
   batch's integration surface, so steps 3–5 do not apply; the batch
   touches no ROADMAP.md workstream and adds no feature work.
3. **Stay within one ROADMAP section.** The dispatch layer selects
   workstreams depth-first — all workstreams in a batch belong to
   the same section. Do not pull in workstreams from other sections
   to fill capacity. A smaller, cohesive batch is better than a
   larger, scattered one.
4. **Order for vertical integration.** Workstreams that change
   shared interfaces go first; surface-touching workstreams (UI,
   API endpoints, CLI commands) go last. The surface workstream is
   the integration point that consumes the layers beneath it — it
   wires the batch into a testable vertical slice. If the batch
   has no surface workstream, it is a horizontal layer — flag this
   to the dispatch layer and request guidance.
5. **Identify integration surface.** For each workstream, state
   where the new code connects to the product's visible surface
   (UI component, API endpoint, CLI command, configuration option,
   etc.). If a workstream produces only internal plumbing with no
   path to a user-facing surface in *this* batch, either wire it
   into a consuming surface or defer it until the consuming
   workstream is ready. Horizontal layers cannot be
   integration-tested and their fitness against the spec is
   unverifiable.
6. Write the execution plan as an ordered list of workstreams in
   dependency order, with the integration surface for each.
7. If `--unattended`, proceed immediately. Otherwise, wait for user
   approval before proceeding.

## Phase 2: Setup

1. Fetch origin and resolve the integration **trunk** — the branch a
   finished batch lands on. The dispatch layer passes `$trunk`; if it
   did not, resolve it from the repository's own default branch (do
   not hardcode `main`):

   ```sh
   trunk="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's@^origin/@@')"
   [ -z "$trunk" ] && trunk="$(gh repo view --json defaultBranchRef -q .defaultBranchRef.name 2>/dev/null)"
   [ -z "$trunk" ] && trunk=main
   ```

   Verify `origin/$trunk` is current. Use `$trunk` and `origin/$trunk`
   everywhere a trunk branch is referenced below. For symphonize's own
   repository this resolves to `main`.
2. Re-run the isolation check (Prerequisite) now that `$trunk` is
   resolved. It also catches a dispatch whose trunk is not `main`.
3. **Start the delivery branch at the base.** The dispatch layer passes
   `$base`, the ref the batch builds from, and the refs to merge into it
   (§spec:section-delivery):
   - A ROADMAP batch in a section that already has a section branch
     gets `origin/<section-branch>` as its base and `origin/$trunk` to
     merge, plus the branch of a section it stacks on while that
     section's PR is open.
   - The first batch of a section gets `origin/$trunk`, or the branch of
     the section it stacks on, and nothing to merge.
   - A spec target or repair batch gets `origin/$trunk` and nothing to
     merge.

   When the dispatch layer passed no base, use `origin/$trunk`. Name the
   delivery branch `<type>/<scope>-<slug>` after the batch's
   workstreams; it differs from the section branch the dispatch layer
   names. Its `<type>` is the type you expect the batch's highest-impact
   commit to carry; Phase 5 confirms it against the commits. Re-check
   isolation, then create it:

   ```sh
   git switch -c "$delivery_branch" "$base"
   git merge --no-edit "origin/$trunk"   # once per ref to merge
   ```

   Resolve a merge conflict by hand: read both sides, keep what each
   contributes, and commit the merge. Never resolve it with
   `checkout --ours/--theirs`. Record the merge commit's SHA, and
   whether you resolved a conflict in it: the
   dispatch layer gates the batch's diff from it, so the trunk's changes
   stay out of the review. A merge the batch cannot resolve is a
   blocker; report it and push nothing.
4. Discover the CI command. Read `.github/workflows/ci.yml` (or
   the workflow that runs on `pull_request`). Find the shell command
   in the analysis/test step (e.g. `bash tools/ci.sh`, `make ci`,
   `npm test`). Record it — this is the command you run in Phases
   3 and 4. If the workflow delegates to a script, use the script
   directly. If no CI workflow exists, fall back to whatever
   analysis/test commands the project rules specify.
5. Record your worktree path, branch name, base, merge commit, and CI
   command. After
   context compaction, re-read this file and the plan before
   continuing.

## Phase 3: Implement (inline, sequential)

The batch agent implements every workstream itself, in its own turn.
It spawns no sub-agents — a sub-agent cannot fan out (§spec:batch-agent-leaf).
Vertical-first selection (§spec:vertical-first-batch-selection) makes
each batch a dependency chain, sequential by construction, so inline
execution forfeits no available parallelism.

For each workstream, in the dependency order set in Phase 1:

1. Implement it following the project's standard workflow — test-first
   for code tasks, change-then-verify for operational tasks. New code
   passes each principle's test in the architecture baseline (see
   "Architecture baseline" below), using the mechanisms
   `§spec:architecture` records, and the default mechanism for any
   principle the section leaves open. When the workstream adds an
   entry point or external system the section lacks, add it to the
   section in the same branch.
2. Commit with one conventional-commit message
   (`<type>(<scope>): <description>`). One logical change per commit;
   if a message needs "and," split it.
3. Run the CI command discovered in Phase 2 before moving to the next
   workstream, so cross-workstream breakage surfaces early. Fix
   failures before continuing — do not accumulate them across
   workstreams.

The batch agent stays warm across all workstreams: it carries the plan
and integration context in one window, so each workstream builds on the
last without re-establishing context.

## Phase 4: Verify

When all workstreams are implemented:

1. Run the CI command discovered in Phase 2. This is the
   definitive check — not individual tool invocations. The CI
   command covers formatting, analysis, tests, and any other
   project-specific gates in one pass. Do not push until it
   passes.
2. **Check the architecture baseline.** Run each principle's test
   against the batch's diff and fix every failure with the mechanism
   `§spec:architecture` records. When CI runs a dependency checker, a
   passing CI command already covers principle 2; otherwise check the
   import direction by reading the diff.
   Code that was already in violation before the batch stays in
   `§spec:architecture`'s list of gaps; fix it here only in files the
   batch already touches.
3. Review lints and static analysis — tighten where appropriate.
4. **Verify vertical integration.** For a spec target, check each
   item of the section's observable behavior against the running
   system; these are its pre-defined acceptance tests. For each
   ROADMAP section in the batch, check for `**Verify:**` criteria
   written by `/roadmap`. If present, execute or validate each criterion
   — these are the pre-defined acceptance tests for the vertical
   slice. If absent, confirm that new code is reachable from the
   product's visible surface identified in Phase 1 by describing
   a concrete user-level test path (e.g., "invoke CLI command X,
   observe output Y"). Code that passes unit tests but is
   unreachable from any user-facing entry point is a horizontal
   layer, not a vertical slice — do not ship it. If the project
   has an existing integration test suite, add a test exercising
   the new surface.
5. **Boy Scout Rule — clean up orphaned layers.** If, during
   implementation, you encountered dead code, unintegrated plumbing,
   unused imports, or orphaned registrations in files you modified,
   clean them up in a separate commit. Scope cleanup to files the
   batch already touches — do not audit the entire codebase. Leave
   the code better than you found it.
6. Remove completed workstreams from ROADMAP.md and commit.
7. Update SPEC.md status lines for any sections now complete or
   newly in progress.
8. Compress newly completed spec sections per the compression
   contract below.

A completed section shifts from guiding implementation to documenting
the running system, and compresses accordingly:

<!-- assembled:spec-compression -->
**Retain** — design rationale (constraints, tradeoffs, rejected
alternatives), expensive to reconstruct and the thing that prevents
re-litigation; observable behavior a reviewer can check against the
running system; state machines and transition tables; cross-references
to other sections.

**Remove** — wire formats, protocol tables and command byte values
(point to the protocol's own documentation); algorithm pseudocode and
step-by-step detail (the code owns *how*, the spec owns *what* and
*why*); edge cases obvious from the implementation or its tests;
`shall` language that restates what the code does without adding
rationale.

**Heuristic** — cover a paragraph with your thumb. If the section's
design intent survives, cut it. If the *why* disappears, keep it.
<!-- /assembled:spec-compression -->

The review gates (`/simplify`, `/security-review`, `/code-review`) do **not** run in
the batch agent. They run at the dispatch layer, against the branch
this agent returns — a leaf cannot spawn the reviewer sub-agents the
gates need, and a reporter gate Skill would end this agent's turn before
delivery. The dispatch layer runs `/simplify` itself and runs each
reporter gate in a worker whose findings return to it as a result, so
it goes on to fix the findings and land the batch in the same turn
(§spec:batch-agent-leaf, §spec:simplify-gate,
§spec:pre-pr-review-gates).

## Phase 5: Deliver (return a pushed branch)

The batch agent's completion signal is a **pushed branch and a status
report** — not a PR. The dispatch layer runs the review gates, then
fast-forwards the section branch to this branch, or opens the PR for a
spec target or repair batch (§spec:batch-agent-leaf,
§spec:section-delivery).

1. Push the batch branch to origin under its **conventional name**
   (`<type>/<scope>-<slug>`, e.g. `feat/harden-batch-delivery`). Never
   push under the `worktree-agent-<id>` name the isolation harness
   assigned to this worktree — that name is an implementation artifact,
   not a delivery branch. Create the conventional branch from the
   current HEAD before pushing if the checked-out branch is the
   harness-assigned one. Derive `<type>` from the batch's commits: the
   type of its highest-impact commit, in the order `/conduct:next` step
   5.10 gives (`skills/next/SKILL.md`), so a fix-only batch delivers a
   `fix/` branch. Rename the branch before pushing when its type
   differs.
2. **Return the pushed branch name, your worktree path (`$top`), the
   workstream slug(s), and a status report as your final message.** The report records which
   workstreams shipped, the base the branch started from, the SHA of the
   merge commit from Phase 2 when there is one and whether it resolved a
   conflict, the CI result, and any
   gate-relevant context the dispatch layer needs (for example,
   "doc-only batch — the simplify gate skips"). Report a decision the
   batch made that a person may want to revisit, with a recommendation;
   the dispatch layer carries it into the PR's open decisions. This is
   the completion signal; the dispatch
   layer gates and delivers from the branch.
3. **If delivery cannot complete** — the push fails, or any blocker
   prevents returning a pushed branch — say so explicitly in your final
   message and leave the worktree committed. Do not report success. The
   dispatch layer adopts the committed worktree and finishes delivery
   from there (§spec:batch-delivery).
4. Leave the worktree clean and committed. The dispatch layer removes it
   once origin holds its commits, and re-checks the branch out under a
   name derived from the branch (§spec:batch-isolation).

### Why a branch, not a PR

The batch agent is a leaf and cannot fan out, so it cannot run the
review gates (`/simplify` spawns parallel reviewers; every gate needs an
independent cold reviewer a self-review cannot supply) or survive a
reporter gate Skill (one invoked inline ends the turn that invoked it,
so any phase after it, including delivery, is unreachable). The dispatch
layer runs in the main session, where `/simplify`'s reviewers fan out.
A reporter Skill ends the main session's turn too, so the dispatch layer
runs each reporter gate in a worker and reads its findings as a result.
Returning a branch puts the seam
between the warm worker and the cold reviewers exactly where the
capability boundary falls (§spec:batch-agent-leaf).

The branch in origin is the durable handoff. If this agent fails to push,
the dispatch layer recovers from the worktree's committed work; in-band
resume of a stalled sub-agent is not assumable (§spec:batch-delivery).

## Principles

- **Thin vertical slices.** Every batch delivers a complete path
  from internal logic through to the product's user-facing
  surface. Each slice is independently deployable, testable from
  the outside, and validates its spec section end-to-end. A
  horizontal layer (database schema, service class, utility
  module) is none of these — it ships inventory, not value.
  If a workstream is pure infrastructure, batch it with the
  workstream that consumes it so the slice ships value.
  (Cockburn, *Crystal Clear* — walking skeleton; Wake, "INVEST"
  — the "V" is Valuable.)
- **Boy Scout Rule.** Leave the code better than you found it.
  When modifying a file, clean up orphaned horizontal layers
  (dead code, unintegrated plumbing, unused imports) encountered
  in that file. Scope cleanup to files the batch already
  touches — this is continuous improvement, not a codebase audit.
  (Martin, *Clean Code* — Boy Scout Rule.)
- **Depth-first by section.** Each batch completes workstreams
  within one ROADMAP section before moving on. This keeps agent
  context coherent (one subsystem per batch), produces a vertical
  slice the user can integration-test rather than scattered
  plumbing, and surfaces bugs at wiring time rather than 4-5 PRs
  later.
- **Warm worker, cold reviewers.** The batch agent stays warm —
  it carries the plan and integration context across all phases in
  one window, so inline sequential work is cheap. The review gates
  run at the dispatch layer on a cold reviewer that did not write
  the code; independence is the property a gate exists to provide.
- **Worktree-only execution.** The batch agent runs in an isolated
  worktree. The user's main checkout is never touched. This allows
  parallel `/next` invocations without file-level conflicts.
- **Durable state.** ROADMAP.md and batch-agent.md survive
  compaction via Context Protection. Don't rely on conversation
  memory for execution state.

## Architecture baseline

<!-- assembled:architecture-baseline -->
The architecture baseline is eight principles every project meets from
its first commit, whatever its expected size. They share one root: draw
each module boundary around a decision likely to change, so a change to
that decision stays inside one module (Parnas, "On the Criteria To Be
Used in Decomposing Systems into Modules", 1972). Following them costs
a few lines when code is written; retrofitting them costs a refactor.

Each principle carries an observable **test**, and the test is what
review checks. The **mechanism** that passes the test is the project's
choice, recorded in its `§spec:architecture` section. When the section
records no choice for a principle, the default mechanism applies.

1. **Separate policy from mechanism.** Domain rules live apart from
   I/O, frameworks, protocols, and storage, because the two change for
   different reasons.
   - Test: domain modules import no I/O, framework, or vendor SDK module.
   - Default: a core package for domain rules and an adapters package
     for everything that touches the outside world.
2. **Point dependencies at what changes least.** Volatile code depends
   on stable code. Where the domain needs something from outside, it
   declares the interface and outer code implements it.
   - Test: the import graph has no edge from the core to an adapter or
     an entry point, checked in CI.
   - Default: a dependency checker contract (import-linter for Python,
     dependency-cruiser for TypeScript); review where the language has
     no checker.
3. **Make boundaries explicit and replaceable.** Each external system
   sits behind one interface, so a test or a new vendor substitutes an
   implementation without editing the code that calls it.
   - Test: each external system is reached through one interface, and a
     test substitutes a fake for it.
   - Default: a port interface the core owns, one adapter per external
     system, one fake per port for tests.
4. **Isolate side effects.** Time, randomness, I/O, and mutable state
   stay at the edges, so domain logic is deterministic.
   - Test: domain logic runs in tests on plain values, with no fake
     clock, network, or filesystem.
   - Default: functional core, imperative shell.
5. **Make the domain explicit.** Domain concepts carry names from the
   domain's vocabulary, and types encode their invariants, so invalid
   states fail to construct.
   - Test: domain values cross module boundaries as named types;
     untyped maps, tuples, and raw wire strings stop at the adapter.
   - Default: immutable records (dataclass, struct, record) validated
     at construction.
6. **Keep one source of truth per fact.** Each fact is stored once and
   each invariant is enforced at one point; derived values are computed.
   - Test: no derived value is stored beside its source, and each
     invariant has one enforcing site.
   - Default: computed properties or memoized selectors over source
     state.
7. **Group by reason to change.** Code that changes together lives
   together, and each group exposes as little as possible to the others.
   - Test: a change to one domain concept touches one module group.
   - Default: packages per domain concept, each with a small public
     surface.
8. **Wire dependencies explicitly, at the edge.** Components receive
   their dependencies; one place at the entry point builds and connects
   them.
   - Test: no module holds mutable state at import time, and no
     component reaches a singleton through an import.
   - Default: constructor injection from one composition root per entry
     point.

Heavier patterns are mechanisms for the same principles, chosen only
when a spec section names the constraint that requires them: bounded
contexts (7, for several domain vocabularies or teams), aggregates (6,
for invariants across concurrent writers), CQRS (1 and 6, for read
models that diverge from the write model), and event sourcing (6, for
audit or temporal queries).

Structure that a principle's test requires is not speculative
abstraction: a port in front of an external system, a domain type, and a
composition root stay. An interface with one implementation and no
external system behind it is still speculative.
<!-- /assembled:architecture-baseline -->

## Branching and commits

The batch agent owns the git work for the slice:

- Work on a feature branch — never commit to the trunk. One logical
  unit of work per branch (the batch). Branch naming
  `<type>/<scope>-<slug>` matches the commit scope (e.g.
  `feat/buffer-aware-execution`), never the `worktree-agent-<id>` name
  the isolation harness assigns. Create from the base the dispatch
  layer passes (Phase 2): the section branch for a ROADMAP batch whose
  section has one, `origin/$trunk` for a spec target, a repair batch,
  or a section's first batch. Deliver under the conventional name
  (Phase 5).
- One logical change per commit. If a commit message needs "and,"
  split it into two commits. Use conventional commits:
  `<type>(<scope>): <description>`, where type is one of
  feat fix docs style refactor perf test build ci chore revert.
  Semver mapping: feat = minor, fix = patch, `BREAKING CHANGE`
  footer or `!` = major.

## Quality Gate

A branch is not ready to hand off until analysis and tests pass with
zero failures and zero warnings from new code. Zero is the only
sustainable baseline — every "known failure" that ships becomes
invisible within a session; within two batches the failure count
drifts and real regressions hide behind the noise floor.

- Never hand off with failing tests. The dispatch layer starts a batch
  only on a green trunk (§spec:red-trunk-stops-the-line), so every
  failure in the branch is the batch's own, and "pre-existing" does not
  apply.
- A failing test is evidence. Fix the code under test, or correct the
  test when the test itself is provably wrong (it contradicts the spec,
  or fails from its own setup). Delete a test only when the behavior it
  covers was removed on purpose, and say so in the commit.
- Never skip, loosen, or rewrite a test's expected value to unblock the
  handoff. A test the batch cannot fix stays red, and the batch reports
  it as a blocker.
- Warnings from new or modified code shall be resolved. Warnings from
  untouched code that a checker's baseline already records stay in the
  baseline; untouched warnings no baseline records are added to
  `§spec:architecture` as recorded gaps.
- **Baselines.** A checker's baseline of known violations
  (§spec:debt-ratchet) never gains an entry from a batch. When the batch
  fixes a baselined violation and the checker does not prune its own
  stale entries, remove the entry in the same branch. Adding a checker
  or tightening a rule is the only change that grows a baseline, and
  the commit states the new entries.
- **Skipped tests.** A skip that already exists has a recorded gap in
  `§spec:architecture` naming the test and the reason; add the gap when
  it is missing. A batch adds no new skip.

Two additions for batch work:

- After each workstream during Phase 3, run the CI command. Fix
  failures before starting the next workstream. Do not accumulate
  failures across workstreams.
- Never substitute individual tool invocations (MCP analyze, MCP
  test, etc.) for the CI command. Individual tools miss gates the
  CI script enforces (formatting, lint rules, coverage thresholds).
  The CI command is the single source of truth for "ready to hand off."
