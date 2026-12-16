# symphonize — Roadmap

## Reporter gates keep the loop running §road:gate-workers

### Run each reporter gate in a worker §road:reporter-gate-workers

Run `/security-review` and `/code-review` in steps 5.4 and 5.5 of
`plugins/conduct/skills/next/SKILL.md` as workers whose findings return
as a result, and correct the turn-survival rationale in
`plugins/conduct/protocols/batch-agent.md`. §spec:pre-pr-review-gates
§spec:batch-agent-leaf

**Verify:** Run `/conduct:next` interactively on a batch with executable
code. After the security gate reports, the run goes on to the code-review
gate, CI and the section PR without a prompt from the person. The
security findings appear in the run's output and the section PR's batch
record. Governance-lint passes.

## Safety in the roadmap ranking §road:ranking-safety-key

### Rank named safety hazards with security findings §road:safety-ranking-key

Add safety hazards REQUIREMENTS.md names to the first ranking key in
`fragments/roadmap-ranking.md`, and re-assemble its consumers.
§spec:roadmap-ranking

**Verify:** In a project whose REQUIREMENTS.md names a way the product can
hurt someone, run `/compose:roadmap` on a spec section that addresses it
and has less value than queued feature work: the section lands above the
feature sections, and the PR body lists the reorder with its reason.
Governance-lint passes.

## Generated runtime packages §road:generated-runtime-packages

### Mark runtime-specific steps in the Claude sources §road:runtime-markers

Define a runtime-scoped block marker, teach `tools/build-codex-plugin.py`
to emit each marked step only for its runtime, and fold
`codex-src/next.md` and `codex-src/batch-agent.md` into
`plugins/conduct/skills/next/SKILL.md` and
`plugins/conduct/protocols/batch-agent.md` as marked steps.
§spec:generated-runtime-packages

### Generate every runtime package from its source §road:runtime-generated-only

Delete `codex-src/`, generate the Codex `conduct-next` skill and batch
protocol from the marked sources, and make `tools/test-codex-plugin.py`
fail on any generated file with no source; CI already fails on a stale
regeneration. Depends on §road:runtime-markers.
§spec:generated-runtime-packages

**Verify:** Confirm `codex-src/` is gone. Change a shared rule in
`plugins/conduct/skills/next/SKILL.md`, run
`uv run --no-project python tools/build-codex-plugin.py`, and confirm the
Codex `conduct-next` skill carries the change with no hand edit. Confirm
a Claude-only step is absent from the Codex output and a Codex-only step
absent from the Claude skill. Add a stray file under the generated
`skills/` tree and confirm `tools/test-codex-plugin.py` fails naming it.
CI passes.

## Intent and execution §road:intent-execution

### Declare each plugin's writes and check them in CI §road:writer-declarations

Each plugin declares the governance files and fields it writes, a check
under `tools/` fails CI when two plugins declare one field and names both,
and `.github/workflows/ci.yml` runs it. §spec:document-ownership

### Lint the roadmap forms a builder reads §road:roadmap-forms-lint

Notation's contract documentation defines the ROADMAP section,
workstream, dependency, blocked and `**Verify:**` forms and the section
states, and `plugins/notation/scripts/governance-lint.sh` reports a
workstream with no `§spec:` citation, a ROADMAP section with no
`**Verify:**` block, and a dependency that names no `§road:` workstream,
with tests in `governance-lint.test.sh`. §spec:document-ownership

### Move the roadmap command to conduct §road:roadmap-to-conduct

Move `plugins/compose/skills/roadmap/` to
`plugins/conduct/skills/roadmap/` as `/conduct:roadmap`, update its
declared writes, the fragment registry in `tools/assemble-fragments.sh`,
the Codex package, and every reference in skills and READMEs. Depends on
§road:writer-declarations and §road:runtime-generated-only.
§spec:document-ownership

### State the builder contract §road:builder-contract

Notation's contract documentation states the builder contract's input,
output and policies, and `/conduct:next`
(`plugins/conduct/skills/next/SKILL.md`) cites it for the PR it opens:
each landed section cited, evidence per observable behavior, open
decisions named. Depends on §road:roadmap-forms-lint.
§spec:builder-contract

**Verify:** Run `/conduct:roadmap` on a spec section and confirm it
writes ROADMAP.md, and that `/compose:roadmap` no longer exists. Add a
ROADMAP section with no `**Verify:**` block and a workstream with no
`§spec:` citation, run `/notation:lint`, and confirm it reports both.
Declare a write to SPEC.md status lines in compose as well as conduct and
confirm CI fails naming both plugins and the field. Run `/conduct:next`
on a one-PR spec section and confirm the PR cites the section, gives
evidence per behavior and lists open decisions. CI passes.

## Checked seams §road:checked-seams

### Give each shared fragment an owning plugin §road:fragment-owners

Move each fragment's source into the plugin that owns it (notation for
governance-root resolution and prose style), and make
`tools/assemble-fragments.sh` refuse a fragment whose consumer does not
declare the owner as a dependency. Depends on §road:roadmap-to-conduct.
§spec:checked-seams

### Move the pipeline story to the umbrella plugin §road:pipeline-in-umbrella

`plugins/symphonize/README.md` and its skills state which command
follows which, and compose's and conduct's skills, protocol and hooks
report outcomes as document state, with no reference to each other's
commands. Depends on §road:roadmap-to-conduct. §spec:checked-seams

### Fail CI on a reference outside a plugin's dependencies §road:seam-check

A check under `tools/` fails CI when a plugin's files name another
plugin's commands, files or paths that its `dependencies` do not list,
naming the plugin, the file and the plugin reached; `.github/workflows/ci.yml`
runs it. Depends on §road:fragment-owners and §road:pipeline-in-umbrella.
§spec:checked-seams

### Lint example governance documents §road:notation-examples

Notation holds example governance documents covering every form its
contract defines, and CI lints them and every governance-file example a
skill shows. Depends on §road:roadmap-forms-lint. §spec:checked-seams

**Verify:** Add `/conduct:next` to a compose skill and confirm CI fails
naming compose, the file and conduct. Install compose alone in a test
repository, run `/compose:plan`, and confirm its handoff names document
state and no conduct command; confirm the umbrella README maps it to the
next command. Break the `**Verify:**` form in a roadmap example inside a
skill and confirm CI fails. CI passes.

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

## Theory plugin §road:theory-plugin

### Create theory with its baseline skill §road:theory-baseline

Create `plugins/theory/` with its manifest, marketplace entry and release
component, move the architecture baseline from
`fragments/architecture-baseline.md` into `/theory:baseline`, and declare
theory as a dependency of compose and conduct. Depends on
§road:seam-check. §spec:theory

### Record practices in PRACTICES.md §road:theory-record

`/theory:record` agrees mechanisms with the user, writes `PRACTICES.md`
and the agent instructions line, theory holds an example `PRACTICES.md`
that CI checks, and `/compose:plan` calls it in place of writing
`§spec:architecture`. Depends on §road:theory-baseline. §spec:theory

### Audit the codebase from theory §road:theory-audit

`/theory:audit` takes over the debt audit from
`plugins/compose/skills/plan/SKILL.md`, updates the gaps in
`PRACTICES.md` and reports the trend, and `/compose:plan` calls it on
each run. Depends on §road:theory-record. §spec:theory

### Gate diffs with theory §road:theory-check

`/theory:check` judges a diff against `PRACTICES.md` with the
simplification, security and code-review checks, and the gates in
`plugins/conduct/skills/next/SKILL.md` and the batch agent protocol call
it and `/theory:baseline` in place of the assembled baseline. Depends on
§road:theory-audit and §road:builder-contract. §spec:theory
§spec:builder-contract

**Verify:** In a test repository with no SPEC.md, install theory alone;
confirm nothing else installs. Run `/theory:record` and confirm it writes
`PRACTICES.md` and adds one line to `CLAUDE.md`. Add an outside call with
no timeout, run `/theory:check`, and confirm a finding names the
principle, file and line. Run `/theory:audit` and confirm it records the
gap and reports the count against the previous run. In a full install,
run `/compose:plan` and `/conduct:next` and confirm both use theory and
neither writes `PRACTICES.md`. Confirm
`fragments/architecture-baseline.md` is gone. CI passes.

## Quality baseline §road:quality-baseline

### Add the quality baseline to theory §road:quality-fragment

Add the nine principles, each with its test and default mechanism, to
`/theory:baseline` (`plugins/theory/skills/baseline/SKILL.md`), and
extend `/theory:check` to their tests. Depends on §road:theory-check.
§spec:quality-baseline

### Ask about quality in terms of consequences §road:quality-discover-questions

Reword the quality attribute prompts in
`plugins/compose/skills/discover/SKILL.md` into the consequence questions
§spec:quality-baseline lists, recorded in the requirements' quality
attributes. Depends on §road:quality-fragment. §spec:quality-baseline

### Record the quality principles in PRACTICES.md §road:quality-plan-record

`/theory:record` (`plugins/theory/skills/record/SKILL.md`) records each
quality principle in `PRACTICES.md` as a mechanism, "not applicable" with
its reason, or a user-agreed shortfall with its consequence; applies the
defaults under `--unattended`; `/theory:audit` records quality failures
as gaps; and `/conduct:roadmap` has the first preparatory workstream
install each missing checker. Depends on
§road:quality-discover-questions. §spec:quality-baseline

**Verify:** In a test repository holding a small web service, run
`/compose:discover` and confirm it asks the consequence questions
(downtime, consumers, personal data, internet reach, accessibility) and
records the answers as quality attributes. Run `/compose:plan` and confirm
`PRACTICES.md` holds a row for each of the nine principles, with a
mechanism or "not applicable" and its reason; rerun with `--unattended`
and confirm every applicable row takes its default. Run `/conduct:roadmap`
and confirm the first preparatory workstream installs the dependency
audit, secret scanning, the static analyzer and, for a UI, the
accessibility check. Run `/theory:check` on a diff that adds an outside
call with no timeout and confirm a finding names "Fail explicitly at the
edge" with the file and line. CI passes.

## Development principles §road:development-principles

### Add the development principles to theory §road:principles-fragment

Add the eight named principles and the rules for which governs to
`/theory:baseline` (`plugins/theory/skills/baseline/SKILL.md`), have
`/theory:check` name them in findings, and point the batch agent's
Quality Gate test rules and Boy Scout Rule at them. Depends on
§road:theory-check. §spec:development-principles

### Upgrade dependencies in a section's first batch §road:principles-dependency-upgrade

The batch agent (`plugins/conduct/protocols/batch-agent.md`) upgrades
dependencies in its own commit when it is a section's first batch,
`/conduct:next` (`plugins/conduct/skills/next/SKILL.md`) lists the
moves, adaptations and holds in the section PR body, and the Dependabot
config `/notation:init` (`plugins/notation/skills/init/SKILL.md`)
scaffolds waits three days. Depends on §road:principles-fragment.
§spec:development-principles

**Verify:** Run `/theory:check` on a diff that adds a guard for a case
nobody has seen and pins a dependency to pass CI; confirm the findings
name "Proportionate defenses" and "Ship on current dependencies". In a
test repository with an outdated dependency, run `/conduct:next` on a
two-batch section; confirm the first batch commits the upgrade before any
workstream commit, the section PR body lists each move and hold, and the
second batch leaves the lockfile alone. Run `/notation:init` in an empty
repository and confirm `.github/dependabot.yml` carries a three-day
cooldown. CI passes.

## Spec fidelity §road:spec-fidelity

### Settle complete sections in /compose:plan §road:settle-sections

`/compose:plan` settles each `complete` section it finds unsettled,
replacing the compression contract in `fragments/spec-compression.md`
and the plan skill with settling, and `/conduct:clean` and the batch
agent stop compressing. Depends on §road:fragment-owners.
§spec:spec-fidelity §spec:document-ownership

### Trace requirements and spec in lint §road:req-spec-trace

`plugins/notation/scripts/governance-lint.sh` reports each success
criterion no SPEC section cites and each SPEC section that cites no
requirement, with tests in `governance-lint.test.sh`.
§spec:spec-fidelity

### Cite sections from acceptance checks §road:acceptance-citations

Notation's contract defines how an acceptance check cites a section,
and `/notation:lint` reports each observable behavior of a `complete`
section no check cites, each citation to a missing section, and each
section's computed state, accepting status lines and reporting the
sections still on one. Depends on §road:req-spec-trace.
§spec:spec-fidelity §spec:document-ownership

### Keep spec and code in step §road:spec-drift

`/conduct:next` requires a PR that changes observable behavior to change
the section that states it, and `/theory:audit` reports each
contradiction between a section, its code and its checks, with the
section, file and line. Depends on §road:acceptance-citations and
§road:theory-audit. §spec:spec-fidelity

**Verify:** Mark a SPEC section `complete` with an observable behavior
no check cites, run `/notation:lint`, and confirm it reports the
behavior; add a check citing the section and confirm the report clears
and lint shows the section's computed state. Add a section that cites no
requirement and confirm lint reports it. Run `/compose:plan` on a
repository with a completed section holding plan-time text and confirm
the text goes while boundary behavior stays. Run `/conduct:next` on a
change to behavior with no spec edit and confirm it stops. Change code
to contradict its section, run `/theory:audit`, and confirm it reports
the section, file and line. CI passes.

## Package extraction §road:package-extraction

### Find extraction candidates in the theory audit §road:extraction-candidates

`/theory:audit` (`plugins/theory/skills/audit/SKILL.md`) lists
extraction candidates in `PRACTICES.md`, presents each new one once
with a recommendation, records a declined candidate until a new consumer
appears, and reports how many module groups each recent section touched.
Depends on §road:theory-audit. §spec:package-extraction

### Schedule an accepted extraction §road:extraction-roadmap

`/conduct:roadmap` (`plugins/conduct/skills/roadmap/SKILL.md`) turns an
accepted candidate into a section whose batches move the module into a
workspace package with its own manifest, tests, CI job and release
component, and point each consumer at it. Depends on
§road:extraction-candidates. §spec:package-extraction

**Verify:** In a test repository where a module that imports no domain
code is imported by two module groups, run `/theory:audit`; confirm it
lists the candidate and presents it with a recommendation. Decline it,
run `/theory:audit` again, and confirm it does not ask again. Accept it
in a fresh run, run `/conduct:roadmap`, and confirm an extraction section
appears whose workstreams name `packages/<name>`. Confirm a module with
one consumer is never proposed, and the audit reports module groups per
section. Governance-lint passes.

## Measured value §road:measured-value

### Run command evals against fixture repositories §road:command-evals

Build an eval harness that runs a command against a fixture repository
in a sandbox and grades the result, with first evals for
`/theory:check` and `/theory:audit` on seeded defects, `/compose:discover`
on a buried requirement, and `/compose:plan` output. Depends on
§road:theory-check. §spec:measured-value

### Run the ablation benchmark §road:ablation-benchmark

Run each fixture's brief through the bare agent, compose, compose with
theory, and the full pipeline, five times each, with two follow-up
change requests, graded by the fixture's hidden acceptance suite outside
the sandbox. Blocked — the fixtures and their acceptance suites live in a
private repository a person creates. Unblocked when that repository
exists. Depends on §road:command-evals. §spec:measured-value

### Rebuild a part from its documents §road:rebuild-eval

Give an agent one section's or package's governance documents with no
code or checks, build it in the sandbox, and run the part's acceptance
checks against the rebuild, reporting each failing check as a spec gap.
Depends on §road:command-evals and §road:acceptance-citations.
§spec:measured-value §spec:spec-fidelity

### Report value per release §road:benchmark-report

Record each release's benchmark and rebuild results beside the previous
release's, and propose cutting or shrinking a part whose gain falls
within the spread across two model releases. Depends on
§road:ablation-benchmark and §road:rebuild-eval. §spec:measured-value

**Verify:** Run the `/theory:check` eval and confirm it reports defects
found and false reports against the seeded set. Run the benchmark on one
fixture and confirm the report lists each configuration's acceptance
results, regressions, tokens, time, decisions asked and PRs read, with
the spread over five runs. From inside a configuration's sandbox, confirm
the acceptance suite is unreachable on disk and over the network. Run
the rebuild eval on one package and confirm each failing check names a
section. Confirm the release report compares with the previous release.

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

## Codex support checks §road:codex-support-checks

### Resolve adapter paths from an installed package §road:codex-installed-paths

`tools/test-codex-plugin.py` installs the built package into a temporary
Codex plugin cache and confirms each adapter's source path resolves
there. Depends on §road:runtime-generated-only. §spec:codex-support

### Report missing Codex capabilities before changing the project §road:codex-capability-preflight

The adapter body `tools/build-codex-plugin.py` writes checks for each
operation a workflow needs (a git remote, linked worktrees, an
authenticated `gh`) and reports the missing ones before any change.
Depends on §road:codex-installed-paths. §spec:codex-support

**Verify:** Confirm the
test reports each adapter path resolved from the temporary install. In a
directory with no git remote and no `gh` login, run `conduct-next` under
Codex and confirm it lists both missing capabilities and changes no file.
CI's Codex package step and governance-lint pass.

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
