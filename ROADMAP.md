# symphonize — Roadmap

## Batch isolation hardening §road:batch-isolation

### Check a delivered PR out for testing §road:review-checkout

`/conduct:review` (`plugins/conduct/skills/review/SKILL.md`) checks the
PR out into a readable worktree and prints its path. Reported in #187.
§spec:batch-isolation

**Verify:** In a clone with an uncommitted change on the trunk, run
`/conduct:next`; confirm the change survives, the local trunk ref is
unmoved, and `git worktree list` shows only readable names. Run
`/conduct:review <PR>`; confirm it prints a readable worktree path
holding the PR's head. Governance-lint passes.

## Batch delivery branch-type inference §road:batch-branch-type

### Infer delivered branch and PR title type from batch commits §road:batch-delivery-type-inference

`plugins/conduct/protocols/batch-agent.md` Phase 6 hardcodes the
delivery type to `feat` — the branch example is `feat/<slug>` (step 1)
and the PR title is `feat: batch — <summary>` (step 2) — even when the
batch contains only `fix` commits. Under conventional-commit
semantics the umbrella type should match the batch's highest-severity
commit type, so release-please versions the squashed merge correctly
(a fix-only batch cuts a patch, not a minor). Derive `<type>` for both
the delivered branch name and the PR title from the batch's actual
commit types. Surfaced while triaging #128, whose primary defect — the
`worktree-agent-<id>` branch leak — is already fixed by
§spec:batch-delivery (PR #174). §spec:batch-delivery

**Verify:** Run a batch whose workstreams produce only `fix` commits;
confirm the delivered branch is `fix/<scope>-<slug>` and the PR title
is `fix: batch — <summary>`. Run a batch containing at least one
`feat`; confirm the umbrella type is `feat`. `batch-agent.md` Phase 6
and §spec:batch-delivery agree the delivered type is derived, not
hardcoded. Governance-lint passes.

## Release-aware clean checks §road:release-aware-clean

### Per-tool release check in /conduct:clean §road:clean-release-check

Detect the release tool from `.flywheel.yml` / `release-please-config.json`
/ neither and run the matching advisory check (flywheel eligibility, next
release-please PR, or manual CHANGELOG/tag reminder) in
`plugins/conduct/skills/clean/SKILL.md`, mirroring the re-run detection signals
`/notation:init` already reads. §spec:release-automation-options

### Skip the [Unreleased] check when a tool writes the changelog §road:clean-unreleased-tool-owned

`/conduct:clean` (`plugins/conduct/skills/clean/SKILL.md`) checks
`[Unreleased]` only in a manual-release repo, and no batch edits a
tool-managed CHANGELOG.md. Reported in #184. §spec:release-automation-options

**Verify:** Run `/conduct:clean` in a flywheel-scaffolded repo with
unreleased commits — confirm it reports the commits are eligible for a
managed-branch release. In a release-please repo — confirm it reports the
next release PR picks up the commits. In a manual repo — confirm it checks
CHANGELOG.md `[Unreleased]` and reminds to tag. In the flywheel and
release-please repos, confirm no `[Unreleased]` check runs. The check reads
repo state and does not invoke the release tool. Governance-lint passes.


## README freshness in the execution loop §road:readme-freshness

### Reconcile README.md when a batch changes governance §road:batch-readme-refresh

The batch agent updates ROADMAP.md and SPEC.md status lines as it
delivers (`plugins/conduct/protocols/batch-agent.md`, delivery phase)
and `plugins/conduct/skills/next/SKILL.md` removes shipped workstreams, but
nothing revisits README.md — so its compression of the governance files
decays silently. Governance-lint catches only the loud half: a deleted
spec section leaves a dangling `§` reference and hard-fails, while a
section rewritten under the same slug leaves the README's summary of it
wrong and every check green. Add a README-reconciliation step to the
batch agent's delivery phase and to `next.md`: for each governance
section the batch touched, confirm the README's derived claims still
hold and correct them in the governance commit. §spec:readme-derivable

**Verify:** Run `/conduct:next` on a workstream that rewrites a SPEC
section the README summarizes without changing its slug. Confirm the
delivered PR updates README.md alongside SPEC.md and ROADMAP.md, and
that the README's claim matches the rewritten section. Run a batch
touching no README-derived claim and confirm it adds no README churn.
Governance-lint passes.

## Shell test suites run nowhere §road:shell-tests-unrun

### Run the shell test suites in CI §road:ci-runs-shell-tests

`ci.yml` has no job that executes a test, so both suites in the tree —
`plugins/conduct/hooks/reconcile-repo-state.test.sh` and
`plugins/notation/scripts/governance-lint.test.sh` — pass or fail
unobserved. Add a job that runs every `*.test.sh` and fails on any
non-zero exit. Blocked on the reconcile suite first: it reports three
failures locally, in fixtures whose commits a contributor's global
`core.hooksPath` can reject, and a suite that fails on a developer
machine cannot gate CI until it is hermetic. Diagnose those three,
then wire the job. §spec:reusable-ci

**Verify:** Run each suite on a machine carrying a global `commit-msg`
hook that enforces conventional commits, and confirm both pass — the
fixtures isolate themselves from it. Push a branch whose test file
returns non-zero and confirm CI fails; revert and confirm it passes.

## Cross-repo contract verification §road:cross-repo-contract

### Exercise the reusable workflow from a second repository §road:cross-repo-smoke

Symphonize calls `governance-lint.yml` through a local `uses: ./…`, which
resolves `job.workflow_repository` and `job.workflow_sha` to this
repository and this commit. An adopter calls it cross-repo, where both
differ and a wrong value is fatal. No test covers that path, which is how
v0.2.7 shipped a workflow that could not run anywhere but here with CI
fully green. Add a job that calls the reusable workflow the way an
adopter does — a fixture repository, or a scheduled call from one — so
the divergence is exercised before a tag moves. §spec:governance-lint

**Verify:** Introduce a deliberately wrong contract ref and confirm the
cross-repo check fails while the local dogfooded call still passes —
that asymmetry is the whole point. Restore it and confirm both pass.
Governance-lint passes.

### Make a workflow-only fix reachable by adopters §road:workflow-release-trigger

`.github/workflows/governance-lint.yml` sits outside every release-please
package path, so a commit touching only it cuts no release and the
floating tag adopters pin never advances to include it. PR #208 was
stranded this way and reached adopters only because #209 happened to
touch `plugins/notation/` in the same release; the fix for #209's own
adopter break hit it again. Give the workflow a package-path presence —
sync it into `plugins/notation/` through the `COPIES` registry, or add a
release trigger that watches it — so a fix to the contract's CI half
reaches adopters on its own. §spec:governance-lint

**Verify:** Land a change touching only `.github/workflows/` and confirm
release-please opens a release PR for notation. Confirm the floating
`notation--v0` tag then resolves to a commit containing that change.
Governance-lint passes.

## Section delivery §road:section-delivery

### Land each batch on its section's branch §road:section-branch

`/conduct:next` (`plugins/conduct/skills/next/SKILL.md`) and the batch
agent protocol (`plugins/conduct/protocols/batch-agent.md`) build each
ROADMAP batch from its section branch, open the section's draft PR on the
first batch, gate each batch's diff with `/simplify`, `/security-review`,
`/code-review` and CI, and fast-forward the section branch in place of
opening a batch PR; §spec:batch-delivery and §spec:pre-pr-review-gates are
updated to match. §spec:section-delivery

### Keep the section PR body current §road:section-pr-body

`/conduct:next` rewrites the section PR's title and body after each batch,
listing landed workstreams, gate results, the debt line and the open
decisions. Depends on §road:section-branch. §spec:section-delivery

### Mark the section PR ready when its criteria pass §road:section-ready

`/conduct:next` and `/conduct:orchestrate`
(`plugins/conduct/skills/orchestrate/SKILL.md`) check the section's
`**Verify:**` criteria after its last workstream, record the evidence, mark
the PR ready for review, and move on to the next section, stacking on the
section branch when the next section depends on it. Depends on
§road:section-pr-body. §spec:section-delivery

**Verify:** In a test repository whose ROADMAP section holds two
workstreams that land in separate batches, run `/conduct:next` twice.
Confirm GitHub shows one draft PR for the section and no batch PRs, and
the section branch holds both batches' commits. Confirm the PR body lists
both workstreams, each batch's gate results and the open decisions. After
the last workstream, confirm the PR is ready for review with evidence for
each `**Verify:**` criterion. Run `/conduct:next §spec:<slug>` on a
single-PR spec section and confirm it still opens its own PR.
Governance-lint passes.
