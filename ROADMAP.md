# symphonize — Roadmap

## Batch isolation hardening §road:batch-isolation

### Confirm isolation from git before any git command §road:isolation-check

In `plugins/conduct/protocols/batch-agent.md`, replace the
`--show-toplevel` prerequisite with the git-state check, the stop on
failure, and the ban on destructive commands before isolation is
confirmed. Reported in #192. §spec:batch-isolation

### Refuse a second loop in the same clone §road:one-loop-per-clone

`/conduct:next` (`plugins/conduct/skills/next/SKILL.md`) detects another
loop running in the same clone and refuses to start. Depends on
§road:isolation-check. Reported in #192. §spec:batch-isolation

### Give every dispatched worktree a readable name §road:readable-worktrees

Dispatch in `plugins/conduct/skills/next/SKILL.md` and delivery in
`plugins/conduct/protocols/batch-agent.md` leave no `agent-<hash>`
worktree behind the delivered PR. Reported in #188. §spec:batch-isolation

### Check a delivered PR out for testing §road:review-checkout

`/conduct:review` (`plugins/conduct/skills/review/SKILL.md`) checks the
PR out into a readable worktree and prints its path. Depends on
§road:readable-worktrees. Reported in #187. §spec:batch-isolation

**Verify:** In a clone with an uncommitted change on the trunk, run
`/conduct:next`; confirm the change survives, the local trunk ref is
unmoved, and `git worktree list` shows only readable names. Start a second
`/conduct:next` in the same clone while the first runs; confirm it refuses.
Force a batch into the main checkout; confirm it stops before any git
command. Run `/conduct:review <PR>`; confirm it prints a readable worktree
path holding the PR's head. Governance-lint passes.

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
