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

## Quality baseline §road:quality-baseline

### Write the quality baseline fragment §road:quality-fragment

Write `fragments/quality-baseline.md` with the nine principles, each with
its test and default mechanism, enroll it in `tools/assemble-fragments.sh`
for `plugins/compose/skills/plan/SKILL.md`,
`plugins/compose/skills/review/SKILL.md` and
`plugins/conduct/protocols/batch-agent.md`, list it in
`fragments/README.md`, and extend the simplify gate's revert rule in
`plugins/conduct/skills/next/SKILL.md` to its tests.
§spec:quality-baseline

### Ask about quality in terms of consequences §road:quality-discover-questions

Reword the quality attribute prompts in
`plugins/compose/skills/discover/SKILL.md` into the consequence questions
§spec:quality-baseline lists, recorded in the requirements' quality
attributes. Depends on §road:quality-fragment. §spec:quality-baseline

### Record the quality principles in §spec:architecture §road:quality-plan-record

`/compose:plan` (`plugins/compose/skills/plan/SKILL.md`) records each
quality principle as a mechanism, "not applicable" with its reason, or a
user-agreed shortfall with its consequence; applies the defaults under
`--unattended`; audits for quality failures as gaps; and
`/compose:roadmap` (`plugins/compose/skills/roadmap/SKILL.md`) has the
first preparatory workstream install each missing checker. Depends on
§road:quality-discover-questions. §spec:quality-baseline

**Verify:** In a test repository holding a small web service, run
`/compose:discover` and confirm it asks the consequence questions
(downtime, consumers, personal data, internet reach, accessibility) and
records the answers as quality attributes. Run `/compose:plan` and confirm
`§spec:architecture` holds a row for each of the nine principles, with a
mechanism or "not applicable" and its reason; rerun with `--unattended`
and confirm every applicable row takes its default. Run `/compose:roadmap`
and confirm the first preparatory workstream installs the dependency
audit, secret scanning, the static analyzer and, for a UI, the
accessibility check. Run `/compose:review` on a diff that adds an outside
call with no timeout and confirm a finding names "Fail explicitly at the
edge" with the file and line. The fragment drift check and
governance-lint pass.

## Development principles §road:development-principles

### Write the development principles fragment §road:principles-fragment

Write `fragments/development-principles.md` with the eight named
principles and the rules for which governs, enroll it in
`tools/assemble-fragments.sh` for
`plugins/conduct/protocols/batch-agent.md`,
`plugins/compose/skills/review/SKILL.md` and the `/code-review` gate in
`plugins/conduct/skills/next/SKILL.md`, point the Quality Gate's test
rules and the Boy Scout Rule at it, and list it in `fragments/README.md`.
§spec:development-principles

### Upgrade dependencies in a section's first batch §road:principles-dependency-upgrade

The batch agent (`plugins/conduct/protocols/batch-agent.md`) upgrades
dependencies in its own commit when it is a section's first batch,
`/conduct:next` (`plugins/conduct/skills/next/SKILL.md`) lists the
moves, adaptations and holds in the section PR body, and the Dependabot
config `/notation:init` (`plugins/notation/skills/init/SKILL.md`)
scaffolds waits three days. Depends on §road:principles-fragment.
§spec:development-principles

**Verify:** Run `/compose:review` on a diff that adds a guard for a case
nobody has seen and pins a dependency to pass CI; confirm the findings
name "Proportionate defenses" and "Ship on current dependencies". In a
test repository with an outdated dependency, run `/conduct:next` on a
two-batch section; confirm the first batch commits the upgrade before any
workstream commit, the section PR body lists each move and hold, and the
second batch leaves the lockfile alone. Run `/notation:init` in an empty
repository and confirm `.github/dependabot.yml` carries a three-day
cooldown. The fragment drift check and governance-lint pass.

## Package extraction §road:package-extraction

### Find extraction candidates in the plan audit §road:extraction-candidates

`/compose:plan` (`plugins/compose/skills/plan/SKILL.md`) lists
extraction candidates in `§spec:architecture`, presents each new one once
with a recommendation, records a declined candidate until a new consumer
appears, and reports how many module groups each recent section touched.
§spec:package-extraction

### Schedule an accepted extraction §road:extraction-roadmap

`/compose:roadmap` (`plugins/compose/skills/roadmap/SKILL.md`) turns an
accepted candidate into a section whose batches move the module into a
workspace package with its own manifest, tests, CI job and release
component, and point each consumer at it. Depends on
§road:extraction-candidates. §spec:package-extraction

**Verify:** In a test repository where a module that imports no domain
code is imported by two module groups, run `/compose:plan`; confirm it
lists the candidate and presents it with a recommendation. Decline it,
run `/compose:plan` again, and confirm it does not ask again. Accept it
in a fresh run, run `/compose:roadmap`, and confirm an extraction section
appears whose workstreams name `packages/<name>`. Confirm a module with
one consumer is never proposed, and the plan reports module groups per
section. Governance-lint passes.

## Agent merge §road:agent-merge

### Review each ready section with an independent model §road:agent-merge-reviewer

`/conduct:next` (`plugins/conduct/skills/next/SKILL.md`) runs the
project's independent reviewer, the Codex CLI by default, on the whole
section and its evidence once the section PR is ready, and records its
findings in the PR; `/compose:plan` records the reviewer in
`§spec:architecture`. §spec:agent-merge

### Revert an agent merge that turns the trunk red §road:agent-merge-revert

`/conduct:next`'s red-trunk check (`plugins/conduct/skills/next/SKILL.md`)
reverts an agent merge before any other work, then dispatches a repair
batch for the reverted section. §spec:agent-merge

### Merge qualifying section PRs without a person §road:agent-merge-rule

`/conduct:next` merges a ready section PR when the project has opted in,
every criterion has evidence, no mechanical signal or tag marks a costly
change, the independent review passed and CI is green;
`/compose:plan` records the opt-in, recommends release-please, and
reports merges made without a person; `/conduct:orchestrate`
(`plugins/conduct/skills/orchestrate/SKILL.md`) continues past a merged
section. Depends on §road:agent-merge-reviewer and
§road:agent-merge-revert. §spec:agent-merge

**Verify:** In a test repository that has opted in, with the Codex CLI
installed, run a section that changes only internal code; confirm the
independent review runs and the section PR merges without a person.
Run a section that adds a migration file and confirm its PR stays open
with the migration heading the open decisions. Run a section that changes
a contract test snapshot without the agent tagging it and confirm it stays
open. Without the Codex CLI, confirm no section merges. After an agent
merge, make the trunk's CI fail and run `/conduct:next`; confirm it
reverts the merge before other work, then dispatches a repair batch.
Confirm `/compose:plan` reports the merges made without a person.
Governance-lint passes.

## Codex support checks §road:codex-support-checks

### Check the Codex workflows against their Claude sources §road:codex-drift-check

`tools/test-codex-plugin.py` fails when a behavior `codex-src/next.md` or
`codex-src/batch-agent.md` states disagrees with
`plugins/conduct/skills/next/SKILL.md` or
`plugins/conduct/protocols/batch-agent.md`, keyed on a list of shared
rules both copies name. §spec:codex-support

### Resolve adapter paths from an installed package §road:codex-installed-paths

`tools/test-codex-plugin.py` installs the built package into a temporary
Codex plugin cache and confirms each adapter's source path resolves
there. Depends on §road:codex-drift-check. §spec:codex-support

### Report missing Codex capabilities before changing the project §road:codex-capability-preflight

The adapter body `tools/build-codex-plugin.py` writes checks for each
operation a workflow needs (a git remote, linked worktrees, an
authenticated `gh`) and reports the missing ones before any change.
Depends on §road:codex-installed-paths. §spec:codex-support

**Verify:** Edit the section-branch cleanup rule in
`plugins/conduct/skills/next/SKILL.md` only, run
`tools/test-codex-plugin.py`, and confirm it fails naming the rule; make
the same edit in `codex-src/next.md` and confirm it passes. Confirm the
test reports each adapter path resolved from the temporary install. In a
directory with no git remote and no `gh` login, run `conduct-next` under
Codex and confirm it lists both missing capabilities and changes no file.
CI's Codex package step and governance-lint pass.
