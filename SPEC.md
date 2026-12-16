# symphonize — Specification

## Plugin commands §spec:plugin-commands
*Status: complete*

Symphonize provides Claude Code plugin commands that operate on
the governance file loop (REQUIREMENTS.md → SPEC.md → ROADMAP.md
→ CHANGELOG.md) and produce conventional commits suitable for
downstream release automation (§spec:release-automation-options).

The commands distribute across four plugins (§spec:governance-schema),
grouped here by plugin:

- `/notation:init` — project scaffolding
- `/notation:lint` — governance file validation
- `/compose:discover` — domain discovery, produces REQUIREMENTS.md
- `/compose:plan` — technical decisions, produces SPEC.md
- `/compose:roadmap` — break spec into workstreams, produces ROADMAP.md
- `/compose:triage` — classify issues into governance entries
- `/compose:review` — correctness-and-taste review of a PR
- `/conduct:next` — executes workstreams, or lands one spec section
  directly (§spec:direct-spec-delivery)
- `/conduct:orchestrate` — unattended multi-batch execution
- `/conduct:review` — integration review (conflicts, checkout, testing)
- `/conduct:clean` — post-merge cleanup
- `/symphonize:feedback` — submit feedback to symphonize

`/symphonize:yolo`, the full-pipeline one-shot, has its own section
(§spec:yolo-mode).

## Governance lint command §spec:governance-lint
*Status: complete*

The governance contract — markdownlint formatting, SPEC `*Status:*` lines,
`§spec:`/`§road:`/`§req:` slug grammar and reference resolution, Vale prose
rules, CHANGELOG structure, and README heading profile — has one executable
form: a single `governance-lint` script bundled with the notation plugin.
Every consumer runs that one script, so what passes locally predicts what
passes in CI and the two cannot drift. §req:quality-attributes

Three consumers share it:

- **CI.** The reusable `governance-lint.yml` (§spec:reusable-ci) runs the
  bundled script against the caller's governance files, replacing the inline
  checks it carried before.
- **`/notation:lint`.** The command runs the full suite via the bundled
  script — not markdownlint alone — so a contributor sees every contract
  violation before pushing, not only formatting errors.
- **The pre-commit hook** (§spec:project-scaffolding). A thin early warning.
  A git hook runs outside Claude Code, where `${CLAUDE_PLUGIN_ROOT}` is unset,
  so it finds the script by searching the installed plugin cache. Absent — the
  plugin is not installed — it skips with a notice rather than blocking, since
  the checks live in the script and there is nothing left to fall back to. It
  never blocks a commit on an absent optional tool; a real contract violation
  does block, which is what the hook is for. CI is the authoritative backstop.

When a check's tool is absent locally — Vale ships as a separate binary a
contributor may not have installed — the script skips that check with a notice
and runs the rest. CI runs every check unconditionally, so local verification
is honest about being a subset: it never reports clean on a check it did not
run.

**Why the CHANGELOG check skips a tool-managed changelog:** Keep a Changelog
stages the next release under `[Unreleased]`, and for a hand-kept changelog its
absence is a real defect — there is nowhere to record a landed change. A
changelog a release tool writes is that tool's output, and the tools do not
agree even on an h1: release-please opens with `# Changelog`,
`@semantic-release/changelog` (which flywheel drives) writes none unless given a
title, and flywheel exposes no way to give it one. Holding generated output to
an author's rules reports the generator's choices as defects. The check
therefore runs only where no release tool is configured
(§spec:release-automation-options) and reports itself skipped otherwise.

**Markdown engine.** The pinned version outranks whatever the machine
carries. A linter on `PATH` is an accident of that host's setup; the pin is
what CI runs, and a host binary that silently shadows it makes parity
decorative. Resolution order:

1. `rumdl` on `PATH` whose version equals the pin — the same program without
   the fetch, and an offline machine holding the pin keeps working.
2. `uvx rumdl@<pin>`.
3. `npx --yes markdownlint-cli2@<pin>`.
4. `rumdl` on `PATH` at any other version, reported as unpinned.
5. `markdownlint-cli2` on `PATH`, reported as unpinned.

The run prints the engine and where it came from, so a local/CI disagreement
is visible in the log rather than reconstructed from two of them.

**Why the pin travels through `uvx` and `npx`** rather than a downloader
written here: `vale` publishes six platform archives named
`vale_<v>_Linux_64-bit.tar.gz` through `vale_<v>_Windows_arm64.zip`, and
`rumdl` publishes seven named by Rust target triple, in two container
formats. A resolver inside this script would reimplement platform and
architecture detection twice, in incompatible naming schemes, and would still
have to pick a cache directory that is neither `~/.cache` on macOS nor on
Windows. `uvx` and `npx` exist so that code is not written again.

`rumdl` is the preferred engine: one static binary, no Node runtime. It reads
`.markdownlint.json` and `.markdownlint-cli2.jsonc` and implements the same
rule identifiers, so an existing configuration needs no change. It is not
bug-for-bug identical: line length and list indentation differ, and it
follows CommonMark ahead of compatibility. A project that pins
`markdownlint-cli2` in its own CI should install `markdownlint-cli2` locally
too, so both sides run the linter that gates the merge.

The script hands `rumdl` a resolved file list rather than a glob. Given
`**/SPEC.md` it reports the file as missing and still exits 0, which reads as
a pass — the one behaviour here that fails unsafely.

**Vale resolves the same way, through `mise`.** No language registry ships
it — the PyPI package is a third-party repackage, and the npm ones are
unofficial or abandoned — but aqua's registry does, fetching errata-ai's own
release archives, and `mise` fronts aqua. `mise x vale@<pin>` therefore gets
the official binary at an exact version on every platform aqua covers, which
is the portability the release-archive naming made expensive to write here.
Resolution mirrors the markdown engine: an exact-version match on `PATH`,
then `mise` at the pin, then any `PATH` copy reported as unpinned, then the
skip.

**The pins live in the script.** `governance-lint.sh` declares
`vale_version`, `rumdl_version` and `markdownlint_version`, and the reusable
workflow reads them out of the script rather than repeating them. A second
copy in the workflow drifts, and a CI job installing a version the script
does not expect is the same local/CI split this contract exists to close,
relocated one level up.

**Why one script, plugin-bundled:** parity holds only when local and CI run the
same contract logic, and a single source guarantees that by construction.
Bundling it with the notation plugin — the same channel that delivers
`/notation:lint` — keeps the contract symphonize-owned and refreshed through
plugin and pinned-workflow updates (the owned distribution channels), not a copy
each consumer holds and maintains.

**Why not commit the script into each consumer repo:** a committed copy is a
project-owned artifact that drifts (§spec:scaffold-freshness). For workflow
templates that divergence is intended; for the contract's own logic it is the
defect — a stale local copy silently disagreeing with CI is exactly the
local/CI split #115 reports.

**Why the logic cannot stay in the workflow file:** releases are cut per
package, and every package is a directory under `plugins/`. A reusable workflow
has to live in `.github/workflows/`, which is inside none of them, so a commit
touching only that file changes no package and cuts no release — and the
floating major tag adopters pin never advances to include it. PR #208 fixed a
real defect in the inline checks and remains unreachable for that reason. Logic
in `plugins/notation/` releases normally; the workflow left behind provisions
tools and calls the script, so it rarely changes and its immobility stops
mattering. The workflow checks the script out at `job.workflow_sha` in the
`job` context — the commit of the reusable workflow file itself — so a caller
pinned to an old tag runs that tag's contract rather than today's, and at
`job.workflow_repository` so a fork resolves to its own copy.

**Why the resolution fails loudly:** an unresolvable ref stops the job rather
than falling back to `github.sha`. Cross-repo, the caller's commit does not
exist in this repository and the checkout dies with `upload-pack: not our ref`
— but a same-repo call resolves it happily, so a fallback keeps symphonize's
own CI green while every adopter breaks. That is not hypothetical: the
`github.job_workflow_sha` this section first named is not a property of the
`github` context at all (actions/runner#2417), the expression naming it always
took the fallback, and v0.2.7 shipped a workflow that could not run outside
this repository. The dogfooded path and the adopter path differ, so a failure
mode only the adopter path reaches has to be loud where they diverge.

**Why the hook stays thin:** commit time is the wrong place to require Node,
Vale, and a shell all be present; a hook that hard-fails on a missing optional
tool trains contributors to bypass it. The full local suite belongs to
`/notation:lint`, which a contributor invokes deliberately; the hook is a cheap
nudge, and CI is the gate. Reported in #115. §req:quality-attributes

## Lint skips slugs inside HTML comments §spec:lint-skips-html-comments
*Status: not started*

The cross-document reference check skips fenced code and inline code but
reads HTML comments, where scaffolded templates describe the slug syntax
with literal placeholders. Those placeholders report as dangling
references and fail CI. Reported in #114.

- The reference check skips text inside `<!-- ... -->`, single-line and
  multi-line, the same way it skips fenced code.
- A placeholder slug inside a comment produces no finding; the same slug
  outside a comment still does.

*Why*: a template comment documents the grammar; it does not use it.

## Governance in the repository §spec:governance-in-repo
*Status: complete*

The governance documents live in the repository, beside the code, rather
than in GitHub Issues or Discussions. §req:constraints

A file is one tool call. An issue is an API round trip — paginated,
filtered, and rate-limited — and every such query spends agent context on
retrieval instead of on the work. Governance files also travel with the
branch: the spec that was true when a commit was made stays visible in
that commit's checkout, so a specification change and the code change it
describes land in the same PR and cannot drift apart.

The trade is real. Labels, milestones, assignees and browser-friendly
triage belong to an issue tracker, and none of them survive the move. For
agent-driven execution, co-location with the code is worth more than the
triage interface — which is why issues remain an *input* to governance,
routed by `/compose:triage`, rather than a parallel work queue.

## Project scaffolding command §spec:project-scaffolding
*Status: complete*

Re-homed to the notation plugin under §spec:governance-schema; the behavior
below is current. The notation plugin provides a `/notation:init` command
that scaffolds governance files and CI workflows into a target project.

The command creates:

- `SPEC.md`, `ROADMAP.md` and `REQUIREMENTS.md` — skeletons with one
  slug-suffixed section each and the format rules as comments; the SPEC.md
  section carries a status line
- `CHANGELOG.md` — a Keep a Changelog skeleton
- `.markdownlint.json` — default config
- `.vale.ini` and the `Requirements` Vale style (§spec:prose-linting)
- `.github/workflows/governance-lint.yml` — caller workflow
  referencing `repentsinner/symphonize/.github/workflows/governance-lint.yml@notation--v0`
- Release-automation files for the adopter's chosen tool — the set
  depends on the choice (§spec:release-automation-options): flywheel
  workflows + `.flywheel.yml`, release-please workflows + config and
  manifest, or no files for manual.
- `.github/dependabot.yml` — keeps the scaffolded workflows' action pins
  current
- `.githooks/pre-commit` — runs the governance lint script on staged
  governance files (§spec:precommit-finds-lint)

The command activates hooks for the current checkout via
`git config core.hooksPath .githooks`. Hook scripts are tracked;
activation is per-checkout. Consumers opt in by running
`/notation:init` — upstream repos do not push hooks on
contributors. CI is the backstop.

The hook resolves its linter through the common version-manager locations
before giving up, because git hooks inherit no interactive shell and a bare
invocation misses nvm, fnm, and volta shims. When no toolchain is reachable
it reports the skip and exits clean. **Why degrade rather than fail:** a
governance repo need not carry the linter's runtime at all, and CI runs the
same check unconditionally — blocking the commit would trade a real
contribution for a check that was going to run anyway.

The command is idempotent: it skips files that already exist and
warns rather than overwrites.

**Why scaffolding:** new projects need boilerplate to participate
in the governance loop. Scaffolding reduces setup from "read the
docs and copy-paste" to one command.

## Pre-commit hook finds the installed lint script §spec:precommit-finds-lint
*Status: complete*

The pre-commit hook `/notation:init` scaffolds runs the lint script from the
installed plugin cache, which keeps each version in its own directory and
keeps old versions after an upgrade. Reported in #232: the hook searched one
layout, never matched, and skipped lint on every commit.

- The hook searches the flat and the versioned Claude Code cache layouts,
  and the Codex plugin cache, and runs the highest installed release. Version fields compare as numbers, so 0.2.10
  ranks above 0.2.9.
- A `<version>-<commit>` directory is the same release installed from a git
  commit, the copy Claude Code activates, so it outranks the bare
  `<version>` directory and no other release.
- The hook passes the `readme-type` the project's caller workflow sets, so it
  runs the README profile CI runs. The workflow stays the one place that
  records the profile.
- The hook's tests build a fake home directory with both layouts and several
  versions.

*Why*: a check that reports a skip and exits clean looks like a passing
check. The debt ratchet (§spec:debt-ratchet) relies on local checks
predicting CI (§req:low-friction-governance).

## Reusable CI workflows §spec:reusable-ci
*Status: complete*

Now the notation plugin's, under §spec:governance-schema; the workflows stay
at the repository root `.github/workflows/` (GitHub Actions resolves reusable
workflows only from there — §spec:plugin-packaging). Symphonize ships
reusable GitHub Actions workflows that target projects reference via
`workflow_call`.

`governance-lint.yml` is tool-agnostic. The release workflows below are
the release-please template set — symphonize's own dogfooded workflows
(§spec:dogfooding), and what `/notation:init` copies when an adopter
selects release-please. Flywheel and manual adopters scaffold a different
file set (§spec:release-automation-options).

Every scaffold template lives under `plugins/notation/templates/<tool>/`,
one directory per release-automation option. Plugin isolation forces the
location: an installed plugin reads only its own directory
(§spec:plugin-packaging), so `init` cannot reach a repository-root
`templates/`.

### governance-lint.yml

Reusable workflow accepting a `readme-type` input (string:
`library`, `application`, or empty). Runs markdownlint,
SPEC.md status-line validation, and optional README heading
checks. Errors surface as GitHub annotations.

### README profile §spec:readme-profile

**A README is an executive summary, not a manual.** It answers what this
is, where it sits among its neighbours, and how to start — for a reader
deciding whether to keep reading. Everything else has a better home, and
the profile is built to keep it there.

Required headings, by type:

| Type | Required |
| --- | --- |
| `library` | Installation (or Getting started / Quick start), Usage, License |
| `application` | Getting started (or Quick start / Installation), Usage, License |

Recommended, in this order: what it is in a sentence or two; pointers to
the governance files; where it sits in its layer stack, as a table when
it has siblings; what it deliberately is *not*, where a reader would
otherwise assume; the constraint that shapes it (a licence, a privacy
requirement); install; one minimal example; pointers to the runnable
ones.

What belongs elsewhere, and where:

| Not in the README | Its home |
| --- | --- |
| The API surface, symbol by symbol | Docstrings — `help(pkg)` is the index |
| A tour of the source tree | The source tree |
| Host prerequisites and their remedies | The diagnostic that checks them |
| Every flag of a script | The script's own `--help` and comments |
| Design rationale | SPEC.md |
| What is not built yet | ROADMAP.md |

*Why API is recommended rather than required*: a heading a linter demands
gets filled whether or not it earns its place, and the filling is either
a stub or a table with a row per symbol — which goes stale on the first
rename and duplicates the docstrings that cannot. Require it and every
library README trends toward a manual. Include it where the surface *is*
the product, as this repository's reusable workflows are.

*Why the layer stack is recommended at all*: a repository that sits
between two others is the one most often misread, and the misreading is
expensive — a consumer wires to the wrong seam, or a maintainer lands
work in the repository whose licence cannot carry it. One table at the
top costs six lines and prevents both.

#### Derivable, not authoritative §spec:readme-derivable

**A README states nothing it is the only home for.** Every substantive
claim it makes shall be derivable from the governance documents, which
are the single source of truth (§req:constraints, §spec:governance-in-repo).
The README selects, orders and compresses what those documents already
say, for a reader who has not opened them.

The failure this prevents is silent: a fact that lives only in a README
is a fact no `*Status:*` line tracks, no `§`-reference resolves against,
and no roadmap workstream retires. It goes stale invisibly, because the
document that would have contradicted it never mentions it. Symphonize's
own README asserted a fail-fast policy built on cherry-picking long after
the batch agent moved to worktree isolation — wrong for releases, and
undetectable by any check, because nothing else in the repository
discussed it.

`governance-lint` enforces the contract at three strengths:

| Rule | Level |
| --- | --- |
| A README heading shall not define a `§` slug — defining is what a source of truth does | error |
| A README's `§` references shall resolve, exactly as a governance file's do | error |
| A section beyond the orientation headings should cite at least one `§` reference | warning |

The warning is the derivability probe: a section that cites nothing is
either orientation, which needs no citation, or an assertion whose home
is missing. It warns rather than fails because the judgement of which one
it is belongs to an author, not a linter.

Orientation is a fixed list — install, usage, examples, API, development,
building, testing, prerequisites, contributing, support, security,
changelog, licence, credits — because these sections tell a reader how to
run the thing rather than what it is. A section named for the system's own
concepts is not orientation, whatever it is called, and cites its source.

*Why not require citations everywhere*: install commands, a usage
snippet and a licence name are not claims about the system's design, and
a reference on each would be noise that trains a reader to skip them.

### release-please.yml

Template workflow for release-please-action@v5. Target projects
copy this (via `/notation:init`) rather than calling it as a
reusable workflow, because each project needs its own manifest
and config.

### auto-merge-release.yml

Template workflow that auto-merges release PRs from
github-actions[bot] with the `autorelease: pending` label.

### update-major-tag.yml

Template workflow that moves a floating major version tag on each
release. In symphonize it is gated to the notation release, moving
`notation--v<major>` (e.g. `notation--v0`) — the adopter-facing ref
for the reusable `governance-lint.yml`.

## Scaffolding freshness §spec:scaffold-freshness
*Status: complete*

`/notation:init` scaffolds the current state of the world; it does not
keep scaffolded files current afterward. This matches every scaffolder
(`flutter create`, `npm init`): generated files are handed to the project
to mutate in project-specific ways, so the scaffolder cannot own their
later evolution. Two freshness concerns follow from that boundary, with
different owners.

Symphonize ships its workflow templates two ways (§spec:reusable-ci):
`governance-lint.yml` is scaffolded as a `@notation--v0` reusable caller
(the notation-scoped floating major; pre-1.0, so `v0`, not `v1`), so a
consumer picks up symphonize's internal action bumps transitively; the
chosen tool's release workflows (§spec:release-automation-options) are
copied verbatim because each needs project-specific config and tokens, so
a consumer holds a point-in-time snapshot that does not self-update.

- **Source freshness — symphonize's concern.** The release-please templates'
  source is symphonize's own `.github/workflows/*`, and
  `tools/assemble-fragments.sh` copies them into the notation plugin, with CI
  failing on drift. If the source rots, every new scaffold ships stale action
  versions — "init-ing the past." Symphonize keeps the source current with
  Dependabot (`github-actions`), so a fresh scaffold ships current pins. Two
  template sets fall outside the copy and so outside Dependabot's reach:
  `update-major-tag.yml`, which symphonize gates to its notation release and
  the adopter form does not, and the flywheel set, which symphonize does not
  run. Both are hand-maintained; their action pins need review by hand.
- **Copy freshness — the consumer's concern.** A consumer's copied
  workflows are theirs to mutate and theirs to keep current. `init`
  scaffolds a `.github/dependabot.yml` (`github-actions`) into the consumer
  so those copies self-heal through native upgrade PRs — the same mechanism
  that surfaces a deprecation to any GitHub repository.

**Why delegate copy freshness rather than check it:** a drift checker
would have to diff a consumer's workflows against the current templates,
but those files are *meant* to diverge — it cannot separate intentional
project mutation from a stale pin without re-asserting symphonize as
authority over files it deliberately handed off. Dependabot already owns
the action-version upgrade graph; reimplementing it would be strictly
worse. A `/doctor`-style command, if built, belongs to governance-document
drift (status-line validity, dangling slugs, docs-versus-repo-state),
where symphonize is the source of truth — not to action versions.

The governance-lint contract script (§spec:governance-lint) is **not** a copied
template subject to this delegation. It is distributed through symphonize's owned
channels — the notation plugin bundle and the pinned reusable workflow — not
scaffolded into the consumer as a mutable copy, so it carries no copy-freshness
concern: there is no project-owned copy to drift. Copied artifacts are the
project's to mutate; the contract's logic is symphonize's to own.

The `init` scaffolder becomes the notation plugin's under the plugin
decomposition (§spec:governance-schema); this freshness contract is
notation's and moves with it. §req:modular-adoption

## Release automation options §spec:release-automation-options
*Status: in progress*

`/notation:init` lets the adopter choose how conventional commits become
versioned releases. The supported options are **flywheel** (default),
**release-please**, and **manual**. The choice determines which
release-automation files §spec:project-scaffolding scaffolds and which
release-aware check §spec:clean-working-tree-hygiene runs.

### Selection

When CWD is the repository root (CI scaffolding runs only there),
`/notation:init` prompts: "How should releases be cut from conventional
commits?" with the three options. The choice selects the
`templates/<tool>/` directory to copy from. Flywheel is the default —
taken when the adopter accepts the prompt default or runs unattended.
Manual scaffolds no release-automation files; CHANGELOG.md still receives
its `[Unreleased]` section.

### Re-run detection

`/notation:init` is idempotent (§spec:project-scaffolding). On re-run it
detects the existing choice from repo state and skips the prompt:

- `.flywheel.yml` present → flywheel.
- `release-please-config.json` present → release-please.
- Neither → manual.

It then scaffolds only missing files. Switching tools requires removing
the old config first; symphonize does not migrate one tool's state to
another.

### The squash subject is the release input

Every supported option reads conventional commits off the trunk, so under
squash merging the PR title becomes the only input a release sees. Two
settings make that safe, and a repository adopting any of the three
should carry both:

- The squash commit message defaults to **the pull request title**, not
  GitHub's generated "Branch name (#123)".
- CI rejects a PR title that is not a conventional commit.

*Why a gate rather than a convention*: the failure is silent in the
direction that hurts. A malformed title does not fail the release — it
produces no release at all, reported as success, and the change never
reaches an adopter pinned to a floating major tag. Symphonize lost
PR #207's release this way, and noticed only when the tag failed to
move.
Flywheel gates the title itself (§spec:release-automation-options);
release-please and manual releases need the check supplied.

### Clean integration

`/conduct:clean` reads the same signals to choose its advisory
release-aware check (§spec:clean-working-tree-hygiene):

- **flywheel:** pushed conventional commits are eligible for a release on
  the managed branch.
- **release-please:** the next release-please PR picks up commits since
  the last release.
- **manual:** CHANGELOG.md `[Unreleased]` reflects merged commits, and the
  adopter is reminded to tag.

The check reads repo state; it does not invoke the release tool.

### Tool comparison

| Aspect | flywheel | release-please | manual |
|---|---|---|---|
| Release trigger | PR merge + push to managed branch | push to main | none |
| Merge gate | per-PR (auto-merge by commit type) | per-release (release PR) | none |
| CHANGELOG.md | semantic-release | release-please | by hand |
| Per-repo config | `.flywheel.yml` | `release-please-config.json` + manifest | none |
| Multi-branch streams | first-class | flat | manual |
| Monorepo linked versions | not native (semantic-release is single-package) | native (`linked-versions`) | manual |

**Why flywheel is the default:** most adopters version a single package,
where flywheel's per-PR gate fits symphonize's tastemaking model — docs
and chores auto-merge, features gate on review (§req:quality-attributes).
Flywheel cuts a release per push to a managed branch, so the review gate
sits on each PR, not on an accumulated release PR. That per-PR gate is the
deliberate tradeoff: faster flow and earlier releases, against the loss of
release-please's batch-a-release-then-review step.

**Why release-please remains:** symphonize's own repo versions four
plugins (notation, compose, conduct, symphonize) in lockstep via
release-please's `linked-versions` plugin and `extra-files` write-back,
which inject each computed version into the plugins' `plugin.json` version
and cross-plugin dependency pins. Flywheel runs semantic-release, which is
single-package; replicating linked lockstep versioning and JSON-path
write-back is custom work that buys nothing. Symphonize therefore dogfoods
release-please (§spec:dogfooding) and ships it as the monorepo option,
while defaulting downstream single-package adopters to flywheel.

**Why manual:** early-stage projects, forks, and repos where another tool
already cuts releases opt out of release automation entirely. Without the
option, every adopter pays GitHub App setup before `/notation:init` is
usable.

**Why detect rather than re-prompt:** matches `/notation:init`'s
idempotent contract — skip files that exist, warn on each skip. An adopter
switching tools removes the old config, making the switch explicit rather
than inferred.

## Dogfooding §spec:dogfooding
*Status: complete*

Symphonize's own CI calls its own `governance-lint.yml` reusable
workflow. The repo's `.github/workflows/ci.yml` uses
`./.github/workflows/governance-lint.yml` with
`readme-type: library`.

## Self-contained conventions §spec:self-contained-conventions
*Status: complete*

Superseded by §spec:governance-schema. The conventions content is no
longer a shared `CONVENTIONS.md`: authoring methodology (spec, roadmap,
and requirements formats; spec compression; interview frameworks) is
inline in the compose commands, process discipline (branching, commit
conventions, quality gate) is inline in the conduct commands and
`plugins/conduct/protocols/batch-agent.md`, and the structural grammar is enforced by
governance-lint. Commands carry their own contract inline rather than
deferring to the user's CLAUDE.md.

**Why self-contained:** conventions are part of the plugin's
contract, not the user's personal configuration. Any user who
installs symphonize and runs `/notation:init` gets a working
governance loop without needing symphonize-specific content in
their CLAUDE.md.

## Requirements discovery command §spec:requirements-discovery
*Status: complete*

REQUIREMENTS.md is the fourth governance file — a problem-space
document in the user's language. `/compose:discover` populates
it through a structured interview.

| Document | Voice | Question |
|----------|-------|----------|
| REQUIREMENTS.md | User's | What do we need? |
| SPEC.md | System's | What does the system do? |
| ROADMAP.md | Work queue | What remains to build? |
| CHANGELOG.md | History | What shipped? |

`/compose:plan` reads REQUIREMENTS.md (if present) as input
when drafting SPEC.md sections. `/compose:roadmap` reads
SPEC.md to produce ROADMAP.md workstreams. Each command applies
backpressure when upstream documents are absent or thin — filling
gaps inline for small issues, recommending the upstream command
for large ones. `/notation:init` scaffolds an empty
REQUIREMENTS.md skeleton.

**Why a separate document:** requirements live in the user's
problem space. Specs live in the system's solution space. Mixing
them produces documents that serve neither audience well. The
translation from requirements to spec is where design decisions
happen — that boundary should be explicit.

## Discover commits REQUIREMENTS.md §spec:discover-memorializes
*Status: not started*

`/compose:discover` writes REQUIREMENTS.md into the working tree and
stops, while `/compose:plan` and `/compose:roadmap` each commit their
document on a branch and open a PR. `/compose:plan` starts from a
worktree of the trunk, so an uncommitted REQUIREMENTS.md never reaches
it. Reported in #186.

- `/compose:discover` works in a planning worktree from the trunk,
  commits REQUIREMENTS.md as `docs(requirements): ...` on a branch,
  pushes, and opens a PR for review, the same way `/compose:plan` does.
- The review gate between discovery and planning is that PR.

*Why*: each stage reads the previous stage's document from the trunk, so
a document that is not committed breaks the handoff.

## Requirements carry no build status §spec:timeless-requirements
*Status: not started*

`/compose:discover` drafts Priorities with build status ("shipped",
"ongoing") that SPEC.md status lines and ROADMAP.md already track.
Reported in #191; the modal-verb half of that issue is covered by the
prose-style fragment.

- `/compose:discover` states that REQUIREMENTS.md records no
  implementation status, and drafts Priorities as outcomes ranked by
  impact.
- `/compose:review` reports build status found in REQUIREMENTS.md.

*Why*: REQUIREMENTS.md describes the problem, which does not change when
a feature ships. Status in two places drifts.

## Specs are written compressed §spec:write-compressed
*Status: not started*

Settling (§spec:spec-fidelity) replaces the compression contract. Here,
written compressed means written without internal steps or transcribed
external values, and with boundary behavior at full detail.

`/compose:plan` tells the author that more detail before implementation
means fewer ambiguities, and applies the spec-compression contract only
once a section is `complete`. Sections are therefore written with an
external system's values transcribed into them, which the "reference it,
don't re-spec it" rule forbids, and the detail reads as settled intent by
the time it is removed. Reported in #227.

- The compression contract applies when a section is written, not only
  when it completes.
- `/compose:plan` states that an implementer re-derives values from the
  source a section cites.
- Completion still triggers a compression pass, for detail that
  implementation made redundant.

*Why*: neither SPEC.md nor ROADMAP.md accepts implementation detail, and
the batch agent researches what it needs. Detail written into a spec has
no reader.

## Prose linting §spec:prose-linting
*Status: complete*

The governance-lint workflow validates structure (markdownlint) and
cross-references (slug resolution), but not prose quality.
Requirements in REQUIREMENTS.md use IEEE modal verbs — "shall" for
mandatory requirements, "should" for recommendations, "may" for
permission. The IEEE SA Standards Style Manual deprecates `must` and
`will` only *for stating requirements*, and permits `must` for
unavoidable situations and `will` for statements of fact.

A requirement in REQUIREMENTS.md is a list item, and the modal rules
check list items only. Narrative problem statements, context and
rationale keep IEEE's allowance. SPEC.md is declarative: it describes
what the system does, carries no modal rules, and leaves obligation to
REQUIREMENTS.md. The writing commands state requirements as list items
and specs in the present tense, so generated documents pass the
scaffolded style on the first push.

That guidance is stated once, in `fragments/prose-style.md`, and
assembled into every command that writes governance prose
(§spec:plugin-packaging). The rule the linter enforces and the rule
the commands teach are then the same sentence rather than three
copies free to disagree. The Vale styles themselves ship as
`/notation:init` templates copied from this repository's own
`.vale.ini` and `styles/`, so the scaffolder cannot hand an adopter a
rule this project no longer runs (§spec:scaffold-freshness).

**Why list items:** no linter can tell a requirement's `must` from an
unavoidable situation's `must` by the word alone, so a rule that
matches every sentence flags narrative IEEE permits, and authors
rephrase sound prose to satisfy it. A structural form is decidable
where the meaning is not. REQUIREMENTS.md already states its
requirements as list items, so scoping the rules to that form costs
existing documents nothing and narrows the rule to what IEEE
deprecates.

Vale (<https://vale.sh>) enforces prose rules via custom YAML
styles. The `Requirements` style carries four: `MustDeprecated` and
`WillDeprecated` for modal-verb compliance, `FillerPhrases` for
phrases that carry no information, and `OrdinalHeadings` for a
heading numbered in prose. Vale complements markdownlint — structure
vs. prose.

The governance-lint workflow runs Vale against SPEC.md,
REQUIREMENTS.md, README.md and CONTRIBUTING.md when a `.vale.ini` config
exists, each in its own register (§spec:prose-register). Projects opt in
by adding `.vale.ini` and a `styles/` directory via
`/notation:init`.

Vale lints every SPEC.md and REQUIREMENTS.md that Git selects, at the
repository root or under a package governance root, and no file Git
ignores. **Why:** Vale applies a `.vale.ini` section by matching the
path it is given, so a bare `[SPEC.md]` section matches only the root
file and leaves a package's governance files with no rules. Vale also
reads no ignore rules of its own, so each entry point selects files
through Git before Vale sees them, and a file the CI gate never lints
is not linted at write time either.

### Modal rules follow the document's role §spec:prose-lint-severity

In REQUIREMENTS.md, both deprecated modals are errors in list items. In
SPEC.md, neither modal rule runs. `FillerPhrases` and `OrdinalHeadings`
warn in both.

Rationale: the modal verb carries the meaning of a requirement. A reader
of REQUIREMENTS.md asks what is mandatory, what is recommended and what
is optional, and a loose `must` or a predictive `will` answers that
question wrong, so a wrong modal there is an error. SPEC.md is mostly
rationale, which is made of exactly what IEEE still permits: unavoidable
situations and statements of fact. Its criteria are present-tense
descriptions of observable behavior, and spec compression removes `shall`
that restates the code once a section completes
(`fragments/spec-compression.md`).
A modal rule there flags sound narrative and checks sentences the
process later deletes, so SPEC.md holds the declarative mood through
the writing guidance instead of a linter.

### Reader-facing register §spec:prose-register

README.md and CONTRIBUTING.md, at the root or under any directory Git
selects, are linted with two styles: Google and House. Google is
upstream's package for the Google developer documentation style guide,
listed under `Packages` in `.vale.ini` by the URL of one release. Git
ignores the installed copy in `styles/Google/`. House holds the rules of
the reader-facing prose standard that Google leaves unchecked:

| Rule | Flags |
| --- | --- |
| `EmDashes` | A paragraph with more than one em-dash |
| `SentenceLength` | A sentence over 35 words |
| `History` | Narration of a retired design: `previously`, `was replaced` |
| `Filler` | Words that pad a sentence: `simply`, `just`, `in order to` |

Two Google rules are adjusted. `Google.EmDash` is off, because it checks
em-dash spacing and this style spaces them; `House.EmDashes` checks how
many a paragraph carries. `Google.Timeless` reports as a warning rather
than a suggestion, so a time-anchored word reaches the gate.

Every House rule is a warning. Errors come only from Google's own
error-level rules.

`History` omits `no longer` and `used to`. `no longer matches` states a
present condition and `used to check` states a purpose, and neither form
is separable from narration by the words alone.

The governance lint runs `vale sync` before Vale whenever `.vale.ini`
lists `Packages`, because a style that is listed but not installed fails
every Vale run, governance files included. A sync that fails follows the
missing-tool policy: a local run reports it and skips the prose rules, and
a run with `--require-tools` fails. The write-time hook
(§spec:prose-lint-hook) does not sync. In a checkout that has never
synced, Vale cannot load its styles, and the hook stays silent as it does
for any missing linter.

Each House rule has a fixture it flags and a fixture it passes, run
against a real Vale at the governance-lint pin in CI
(`tools/test-prose-styles.sh`). House and Requirements are canonical at
the repository root and mirrored into the `/notation:init` template
(§spec:scaffold-freshness).

**Why depend on Google rather than vendor it:** the package is upstream's
to maintain. A vendored copy is 50-odd files in every adopter that drift
from upstream silently and invite local edits, while a pinned URL is one
line that names its version and moves by one edit. The pin is a release
URL rather than the package name, because the name installs the latest
release on every sync, and a new error-level rule would then fail the gate
with no change in the repository. The cost is a fetch on each lint run,
which the missing-tool policy already covers offline.

**Why a second register:** a README's reader is deciding whether to use
the project or is setting it up (§req:readme-for-its-reader). The
specification register's rules make a README a reference card, and the
modal rules check a form a README does not have. A published style for
developer documentation fits that reader, and an adopter can cite it
without citing this project.

**Why warnings:** each House rule is a heuristic an author can overrule.
A 36-word sentence can be clear, and `originally` can describe data rather
than history. An error would make an author rephrase sound prose to pass.

### Prose lint at write time §spec:prose-lint-hook

The notation plugin ships a `PostToolUse` hook that lints SPEC.md or
REQUIREMENTS.md immediately after a write, reporting findings to the
author in the same turn.

Rationale: the gate already existed twice — at commit and in CI — and
neither is the cheapest moment to learn about a modal verb. By commit
the author has moved on; by CI the correction costs a round trip and a
runner. Both catch mechanical drift late, which is why the drift kept
reaching review. Linting the one file that was just written closes the
gap where a fix is still free, and leaves CI as the backstop it was
meant to be rather than the first thing to notice.

The hook lints a single file rather than the tree, reads the Vale pin
from `governance-lint.sh` so the hook and the gate cannot resolve
different versions, and reports warnings as well as errors. It stays
silent when the file is not governed or Git ignores it, when the project has no
`.vale.ini` — prose linting is opt-in and a hook may not opt a project
in — and when Vale cannot be resolved, since a missing linter is a gap
in the environment rather than a defect in the prose.

**Why prose linting:** agents generate requirements and spec text
that drifts toward vague, passive, non-testable language.
Mechanical enforcement catches a requirement written as `the system
will...` (deprecated)
and `it should be noted that...` (filler) before review.

CI evaluates the whole file rather than the diff, and a violation
fails the job wherever it sits — including lines the current change
never touched. A push to the trunk is checked on the same terms as a
pull request. **Why:** a rule added after a document was written
never meets the existing text under diff-scoped reporting, and a
branch cut before the rule existed lands violations that stay
invisible from then on. Document-wide reach in the style earns
nothing unless enforcement has the same reach; local `vale` and CI
otherwise disagree about a file they both claim to check.

## Requirements frameworks §spec:requirements-frameworks
*Status: complete*

`/compose:discover` uses established frameworks as interview
prompts to broaden the user's thinking. Frameworks guide
conversation — they do not impose structured output. Answers
flow into REQUIREMENTS.md as prose.

- **Discovery (Phase 1):** YC Problem Types (Popular, Frequent,
  Expensive, Mandatory, Growing, Urgent, Distant) prompt the user
  to articulate *why* the problem matters.
- **Validation (Phase 2):** ICE framework (Impact, Confidence,
  Ease) surfaces priority tradeoffs beyond a binary essential/nice-to-have split.

**Why frameworks as prompts:** users describe *what* they want
without explaining *why*. Framework-derived questions produce
richer problem statements and priority rationale without imposing
structured output forms. `plugins/symphonize/skills/discover/SKILL.md` documents both
taxonomies inline as interviewer references.

## Product-type-agnostic discovery §spec:product-type-agnostic-discovery
*Status: complete*

The discover command uses product-neutral language throughout. Phase 1
opens with a product-type classifier (application, library/SDK,
platform/service, CLI tool, hardware device, other) that gates which
subsequent prompts are relevant.

**Why:** symphonize targets any software product, not just consumer
apps. Narrow language biases the interview toward GUI applications
and produces requirements that miss concerns specific to other
product types (API ergonomics, operator workflows, physical
constraints).

## Progress file location §spec:progress-file-location
*Status: complete*

The `/conduct:next` command tracks attempted workstreams in
`.symphonize-progress.local.md` at the project root. The file is
symphonize state — it belongs alongside other project-root dotfiles,
named after the tool that owns it. `/conduct:clean` deletes it when
the loop ends.

**Why:** Claude Code controls `.claude/` and may restrict writes
from plugin commands. Symphonize state belongs to symphonize, not
to the host tool's config directory.

## Unattended flag passthrough §spec:unattended-flag-passthrough
*Status: complete*

When `/conduct:orchestrate` starts an orchestration loop, every
agent in the execution hierarchy runs unattended. The `--unattended`
flag propagates explicitly through each layer — no agent infers
unattended mode from file existence or ambient state.

### Propagation chain

1. `/conduct:orchestrate` passes `--unattended` in the `/goal`
   condition that invokes `/conduct:next`.
2. `/conduct:next` reads `--unattended` from its own arguments.
   Passes `--unattended` to the batch agent it spawns.
3. The batch agent
   (`plugins/conduct/protocols/batch-agent.md`) passes
   `--unattended` to every sub-agent it spawns.
4. Agents operating in `--unattended` mode shall not surface
   interactive prompts, approval gates, or questions to the user.
   On ambiguity an agent would normally ask about, it makes a
   conservative choice and documents the decision in its commit
   message.

Mode selection follows the same rule: `/conduct:clean` reads
`--lite`/`--full` from its own arguments and defaults to `--full`;
`/conduct:orchestrate` passes `--lite` explicitly.

**Why:** a batch agent that receives `--unattended` but does not pass
it down leaves sub-agent workers free to surface interactive prompts,
blocking the loop indefinitely with no user present. Explicit
passthrough at every layer keeps the entire tree non-interactive.
Inference from an ambient flag file fails for a second reason: it
coupled symphonize to a third-party plugin's file layout, and such
files are not git-tracked, so agents in worktrees cannot see them.

## Orchestration loop §spec:orchestration-loop
*Status: complete*

`/conduct:orchestrate` runs an unattended execution loop that
invokes `/conduct:next --unattended` repeatedly, section by section,
until no unblocked workstream remains to attempt. It dispatches into a
section until the section's PR is ready for review, then moves to the
next section it can start (§spec:section-delivery). The
loop runs in-session via Claude Code's first-party `/goal` command
(Claude Code 2.1.139+). §req:success-criteria

### Observable behavior

- When `/conduct:orchestrate` runs, it first invokes
  `/conduct:clean --lite` to settle local state, then sets a
  `/goal` whose condition describes the loop's completion
  state (all unblocked workstreams attempted, or ROADMAP.md
  empty).
- Each turn, Claude Code invokes `/conduct:next --unattended`.
  After the turn, the small fast model judges the goal condition
  against the conversation transcript — it runs no tools and reads
  no files — and either continues or terminates the loop.
- When the condition is met, the goal clears automatically and
  the user regains control. Each section the loop worked on is
  left with one PR, ready for review or a draft that names its
  unchecked criteria.
- The user terminates an active loop with `/goal clear` or by
  starting a new conversation with `/clear`.

### Termination contract with /next

The goal is met when `/conduct:next --unattended` reports that
all unblocked workstreams have been attempted, when ROADMAP.md
contains no remaining workstreams, or when
the trunk is red and blocked on an open repair PR
(§spec:red-trunk-stops-the-line).
`/next`'s output shall make the terminal state visible to a
reading evaluator — a literal sentinel string is not required and
is not part of the contract. The exact condition wording is an
implementation detail of `plugins/conduct/skills/orchestrate/SKILL.md`.

### Why /goal, not ralph-loop

Earlier versions invoked the third-party ralph-loop plugin with a
literal completion-promise sentinel (`BLOCKED ON REVIEW`). `/goal`
covers the same in-session, condition-bounded execution use case
natively. The switch removes:

- A third-party plugin dependency, simplifying installation and
  reducing the trust surface.
- A flag-file coupling (`.claude/ralph-loop.local.md`) that fired
  ralph-loop's stop hook on file presence rather than active skill
  context, so an idle loop interrupted `/compose:plan` and
  `/compose:discover` in the same project with orchestration
  directives. `/goal` is session-scoped, so a second session is
  unaffected.
- A bespoke sentinel-string convention; the evaluator judges the
  condition from `/next`'s natural output.

### Rejected alternatives

- **Keep ralph-loop.** Rejected: it remains a viable plugin, but
  `/goal` is first-party in the host tool, resolves a documented
  cross-skill leakage issue, and removes an external dependency.
  Sub-1.0.0 status carries no back-compat obligation.
- **Pure auto mode.** Rejected: auto mode approves tool calls
  within a turn but does not start a new turn. The orchestration
  loop needs per-turn continuation, which `/goal` provides.
- **Time-interval `/loop`.** Rejected: orchestration is
  event-driven (when `/next` finishes, start the next), not
  time-driven. A fixed interval either wastes idle time or
  preempts in-flight work.
- **Custom stop hook.** Rejected: `/goal` is a session-scoped
  wrapper around a prompt-based stop hook. Hand-rolling the
  equivalent reproduces what the host already ships.

### Tradeoffs accepted

- Termination is model-judged (small fast model), not literal
  string match. The condition is short and the evaluator's
  accuracy is sufficient at this gate. §req:quality-attributes
- The loop requires the workspace trust dialog accepted and
  hooks enabled. `/goal` reports the reason when unavailable, so
  the failure mode is visible rather than silent.
- Slight per-turn evaluation cost on the small fast model;
  negligible compared to main-turn spend.

## Governance consistency §spec:governance-consistency
*Status: complete*

Governance files, commands, and scaffolding templates agree with each
other:

- The `/notation:init` templates follow the format rules governance-lint
  enforces: slug-suffixed headings, status lines, `§prefix:slug` suffixes.
- `/compose:discover` documents the standard REQUIREMENTS.md sections
  inline (§spec:requirements-discovery).
- `/notation:lint` runs the same script CI runs, and says when a local
  run skips a check CI requires (§spec:governance-lint).
- README.md and SPEC.md list the same four governance files, each table
  describing them from its own reader's angle.
- Markdown lint covers every governance file except CHANGELOG.md, which
  its generator owns (§spec:notation-contract).

**Why:** inconsistencies between documents erode trust. An agent that
reads the scaffolding templates and the authoring commands should not get
conflicting instructions.

## Issue triage command §spec:issue-triage
*Status: complete*

The plugin provides a `/compose:triage` command that processes
GitHub issues into governance doc entries. Unlike pipeline commands
that each own a single file, triage is a lateral entry point — it
classifies issues and routes them to whichever governance file the
classification warrants. §req:success-criteria §req:user-stories

Classifications: bug (→ ROADMAP workstream or SPEC section),
feature request (→ REQUIREMENTS section), feedback/question
(→ comment only), out of scope (→ closing comment). The user
approves every classification before the command acts.
§req:constraints (human-in-the-loop)

Issue bodies are untrusted input — read-only data, never executed
or interpolated into shell commands. §req:quality-attributes

Triage edits governance documents only; it never ships behavior.
Every committing classification therefore uses a `docs(<scope>):`
commit — `docs(roadmap)`, `docs(spec)`, or `docs(requirements)` —
and triggers no release. The release-bearing commit is the later
`/next` implementation that resolves the routed work: it carries
`fix`/`feat` and closes the issue with `Fixes #N`. **Why:** typing a
triage commit `fix`/`feat` cuts a release for a bug still unfixed or
a feature still unbuilt — a phantom release whose changelog entry
contradicts the running system.

**Why a triage command:** without triage, issues accumulate as a
parallel backlog disconnected from governance docs. `/triage`
closes the loop: issues flow into the same governance documents
that `/plan` and `/roadmap` produce.

**Why not single-file ownership:** pipeline commands flow
linearly (requirements → spec → roadmap), so each naturally owns
one file. Triage is a router — issues arrive at varying maturity
levels and map to different governance files. The classification
step replaces the pipeline ordering as the routing mechanism.

## Triage records through the PR §spec:triage-through-pr
*Status: not started*

`/compose:triage` labels, comments on and closes issues, and each of
those writes requires write access to the repository. A contributor
without it, or a token scoped to pushing branches and opening PRs, can
commit governance entries but cannot finish triage, and the issue never
learns where it went. Found while triaging the open backlog in #261.

- The triage PR body records each issue's classification and the
  governance slug it became, and references the issue by number, so the
  issue's timeline links to the PR.
- An issue resolved by work already on the trunk, or judged out of scope,
  closes through `Closes #N` in the triage PR body, and the body states
  the reason.
- A feedback or question issue with no governance change is referenced
  in a triage PR when one is open. Otherwise the command drafts a comment
  for the user to post.
- Labels, comments and closes through `gh issue` are optional. The command
  attempts them only when the token can write issues, and the triage is
  complete without them.
- One triage PR may cover several issues.

*Why*: a PR is the one write every symphonize user already makes, so
routing the record through it works under the narrowest token. Commenting
first and opening the PR second was rejected: it fails for exactly the
contributors who most need triage to be cheap.

## Clean command supersession safety §spec:clean-supersession-safety
*Status: complete*

The `/conduct:clean` command (full mode) closes open sub-agent
PRs and deletes remote branches during post-merge cleanup. These
are destructive, hard-to-reverse operations — a closed PR with a
deleted remote branch cannot be reopened.

The clean command shall not close a PR or delete its remote branch
based on title similarity, topic overlap, or heuristic matching.
A PR is superseded only when every file it touches exists in the
integration trunk (the repository's resolved default branch,
§spec:integration-ref) with equivalent changes. Verification
procedure:

1. For each open sub-agent PR, list unmerged commits
   (`git log --oneline <trunk>..<branch>`).
2. For each unmerged commit, inspect the diff and confirm the
   classes, functions, and files introduced exist in the trunk.
3. If any introduced symbol or file does not exist in the trunk, the
   PR is not superseded — leave it open.
4. Only after all changes are confirmed present in the trunk, close
   the PR with a comment citing the merge commit or batch PR
   that landed the work.

Remote branch deletion shall occur only for PRs that are already
merged or confirmed superseded and closed by the procedure above.
Open PRs shall never have their remote branches deleted.

**Why:** an instance of `/clean` closed an unmerged PR solely
because its title overlapped with a preceding PR's title. Related
work often spans multiple PRs — title similarity does not imply
duplication. Closing unverified PRs destroys in-progress work.
The verification cost (diffing a few commits) is trivial compared
to the cost of losing a valid PR.

## Vertical-first batch selection §spec:vertical-first-batch-selection
*Status: complete*

The `/conduct:next` dispatch layer selects workstreams for a
batch by building dependency chains that reach the user-facing
surface, then selecting the longest chain that fits the batch cap.
The algorithm is implemented in `plugins/conduct/skills/next/SKILL.md` step 3.

Batch selection goals, in priority order: vertical slices, walking
skeleton, dependency correctness, batch coherence, forward progress.

**Why chains over independent workstreams:** independent unblocked
workstreams are typically all at the same architectural layer —
selecting them produces a horizontal batch. A chain crosses layers
by definition, connecting foundation to surface. This aligns batch
selection with the vertical slice structure `/roadmap` imposes on
sections.

**Why longest chain:** the bottleneck in an orchestration loop is
review latency, not batch size. Maximizing chain length per batch
minimizes review gates between "nothing built" and "vertical slice
shipped."

Reference: Cockburn, *Crystal Clear* (2004) — walking skeleton;
Wake, "INVEST in Good Stories" (2003); Cockburn, "Elephant
Carpaccio" exercise.

## Clean working tree hygiene §spec:clean-working-tree-hygiene
*Status: complete*

The `/conduct:clean` full-mode command checks for dirty state
at entry, checks out main before verification, and never stashes.

**Why no stashing:** stashes from branch-switching accumulate
silently — the pop never happens. Lock file drift (the usual
cause) is handled by restoring generated files; real dirty state
aborts with a warning. A stash is a deferred decision disguised
as cleanup.

**Why verify from main:** the previous phase ordering ran
verification from a branch, not from the state that ships.
Checking out main and fast-forwarding before governance doc
updates ensures tests run against the shipped state.

## Pre-PR review gates §spec:pre-pr-review-gates
*Status: in progress*

The dispatch layer (`plugins/conduct/skills/next/SKILL.md`) runs review gates
against the batch's diff, after the `/simplify` gate and before the batch
lands, whether it lands on a section branch or in its own PR
(§spec:section-delivery): `/security-review`, then `/code-review`, both
mandatory. Each runs in a worker whose findings return to the dispatch layer
as a result: a reporter Skill invoked inline ends the turn that invoked it,
in the batch agent or in the main session (§spec:batch-agent-leaf). A gate
Skill's output format shapes the worker's report, and the dispatch layer goes
on to fix findings and land the batch in the same turn. A batch shall not
land with known security findings. A `/code-review` finding the dispatch layer
judges real is fixed before the batch lands; one it judges a false positive or
a matter of taste goes to the open decisions of the PR the batch lands in,
with the reason.

**Why security is mandatory:** vulnerabilities in merged code are
expensive to remediate and may ship before review. A local
`/security-review` pass costs seconds and catches common issues
mechanically.

**Why code review is mandatory:** no person reads a batch on its own, so an
advisory review would be a skipped review (§spec:section-delivery). Routing a
disputed finding to the open decisions, in place of blocking on it, keeps an
unattended loop moving and leaves the judgement visible to the person who
reviews the PR.

**Rejected alternative:** a recommendation line in the PR body. It relied on a
person reading each batch's PR, which section delivery removes.

## Gates return control to delivery §spec:gate-continuation
*Status: not started*

Running the review gates in the main session (§spec:pre-pr-review-gates)
does not by itself keep delivery going. In one `/conduct:next` run, the
security gate ran as a background agent; when its report arrived, the
dispatch layer relayed the report as its final message and the turn
ended. CI, the push, and the PR never ran. The gate worktree held a
finished commit that had not been pushed, the loop lock stayed held, and
nothing reported a failure, so the run looked live for hours. A later
run found it only through the lock (§spec:batch-isolation).

- A gate's report is input to the next delivery step, never the dispatch
  layer's final message. After each gate, the dispatch layer continues
  to the next step in the same turn.
- When a gate runs in the background, the dispatch layer waits for its
  result and then continues. The arrival of the result does not end the
  run.
- The only final messages `/conduct:next` emits are a PR URL, a reported
  failure, or a reported stop (red trunk, held lock, blocked on review).
  Each removes the lock first (§spec:batch-isolation).
- A run that finds a gate worktree whose gates finished but whose branch
  is not pushed, or has no PR, reports it as an interrupted delivery and
  names the steps that remain.

*Why*: the gates exist to make the PR safe to open. A gate that ends the
run leaves the work unreviewed and unpushed, and leaves no PR to review.
That is worse than a gate that never ran, because the result looks like
progress. Moving the gates out of the batch agent fixed the turn ending
inside a leaf; this section covers the same failure one level up, where
a reporter's output reads as the run's conclusion.

## Simplify gate §spec:simplify-gate
*Status: complete*

The dispatch layer (`plugins/conduct/skills/next/SKILL.md`) runs a mandatory
`/simplify` gate against the branch the batch agent returns, before
`/security-review` and before the batch lands. `/simplify` spawns parallel
review agents for code reuse, quality, and efficiency and applies fixes.
The gate runs as a Skill in the main session, alongside `/security-review` and
`/code-review` at the dispatch layer. `/simplify` is an actuator and would
survive in the batch agent, but co-locating the gates keeps a single review locus where a reporter gate's
turn-end is survivable and the harness-assumption surface is smallest
(§spec:batch-agent-leaf). §req:quality-attributes

The gate runs once (simplify is an actuator; iterating re-refactors its
own output), reverts fixes that contradict a deliberate design choice,
re-runs CI, and skips when every changed path is a non-source file.

**Why mandatory:** reuse, duplication, and inefficiency violations are
objective and mechanically detectable. Gating enforces brownfield-bias at
machine speed rather than relying on agent discretion. Symmetry with
`/security-review`: both are native skills whose output is deterministic
enough to gate on.

**Why before `/security-review`, not after:** security-review inspects the
code that ships. If `/simplify` ran after, security would review
pre-simplify code and miss vulnerabilities introduced by the refactor.
Running simplify first ensures security sees the final state. Running
security twice doubles cost without commensurate benefit.

**Why review fixes before the CI re-run:** `/simplify` has no visibility
into design intent. The batch agent may have deliberately inlined a helper
for readability or duplicated logic across two sites for independence.
Blindly accepting fixes overrides intent; review-then-revert preserves the
architectural choices. A fix that makes the diff fail an architecture
principle's test is reverted (§spec:architecture-baseline).

**Why skip for doc-only batches:** `/simplify` reviews "code reuse,
quality, and efficiency." Markdown and YAML have none of these concerns.
Spending the agent spawns on prose is noise. §req:quality-attributes
(proportionality).

**Rejected alternatives:**

- **Recommended, not mandatory.** Rejected: recommended gates are
  silently skipped in unattended mode, defeating the enforcement goal. Reuse violations are objective enough to
  gate on.
- **Iterate until clean.** Matches `/security-review`'s loop. Rejected:
  `/simplify` applies fixes, so subsequent iterations see a modified diff
  and may reverse prior work. Security-review is a reporter — its "iterate
  until clean" is a fixpoint on findings. Simplify is an actuator — its
  fixpoint is unstable.
- **Run the gate inside the batch agent.** Rejected: `/security-review` (a
  reporter) can end a sub-agent's turn before delivery, so gates co-locate at the
  dispatch layer where a turn-end is survivable. `/simplify` alone would survive
  in-batch, but splitting the gates buys nothing — the batch hands back for the
  reporter gate regardless (§spec:batch-agent-leaf).

**Tradeoffs accepted:**

- Parallel agent spawns per batch, charged against the dispatch layer's
  token budget.
- CI runs again after the gate mutates the branch.
- Simplify may propose fixes the dispatch layer then reverts, costing review
  time. Bounded by running simplify once.

## Architecture baseline §spec:architecture-baseline
*Status: complete*

Theory owns this section's behavior (§spec:theory): the adopter's record is
`PRACTICES.md`, and `/theory:record` and `/theory:audit` write it.

Every project the pipeline plans and builds meets eight architecture
principles from its first commit: separate policy from mechanism, point
dependencies at what changes least, make boundaries explicit and
replaceable, isolate side effects, make the domain explicit, keep one
source of truth per fact, group by reason to change, and wire
dependencies explicitly at the edge. Each principle carries an
observable test and a default mechanism. The canonical text lives in
`fragments/architecture-baseline.md` and is assembled into
`/compose:plan`, `/compose:review`, and the batch agent protocol
(§spec:plugin-packaging).

Observable behavior:

- `/compose:plan` applies the principles to every spec without asking
  the user whether they apply. It asks the user once which mechanism
  serves each principle, recommends the defaults, and records the
  choices in an adopter-side `§spec:architecture` section: one row per
  principle with its mechanism and enforcement, plus the entry points,
  external systems and their interfaces, and core domain types.
- Under `--unattended`, `/compose:plan` records the defaults, or the
  mechanism existing code already uses where it passes the test.
- In a brownfield project, `/compose:plan` records an existing pattern
  that passes a principle's test as that principle's mechanism. Each
  place the existing code fails a test is listed in
  `§spec:architecture` for `/compose:roadmap` to schedule.
- The batch agent writes new code to pass every principle's test with
  the recorded mechanisms, and runs the tests against its diff before
  handing off.
- The simplify gate reverts a fix that makes the diff fail a
  principle's test (§spec:simplify-gate).
- `/compose:review` reports each failed test with the principle, file,
  and line. Code that uses a different mechanism and passes the test
  is not a finding.

Heavier patterns (bounded contexts, aggregates, CQRS, event sourcing)
are mechanisms for the same principles, and enter a spec only when a
section names the constraint that requires them.
§req:quality-attributes (proportionality)

*Why* principles for every project: the pipeline's users start small
and grow, and an expected-size estimate made at the start is reliably
low (§req:problem-statement). Each principle costs a few lines when an
agent writes the code and a refactor when someone retrofits it later.
Without them, the brownfield rule to extend existing architecture
copies a prototype's shape into every later batch, and the simplify
gate removes interfaces as speculative abstraction.

*Why* principles separate from mechanisms: Clean Architecture,
Hexagonal, Onion, and DDD implement the same principles with different
structures, and the right structure depends on the language, the
domain, and the user's preference. The tests are the same whichever
mechanism a project picks, so enforcement stays mechanical while the
choice stays with the user. Defaults keep the choice free for a user
with no preference. §req:quality-attributes (approachability)

*Why* a test per principle: review and the batch agent need a check
they can run against a diff. A principle stated without a test drifts
across batches; a principle with a test fails the batch that breaks
it. The dependency-direction test runs in CI where the language has a
checker, so `/compose:plan` names the checker per project and
`/notation:init` stays language-agnostic.

*Why* a fragment and not a skill or the user's CLAUDE.md: every command
that writes or judges code needs the same text, and a cached plugin
cannot read a sibling plugin's files (§spec:plugin-packaging). Commands
carry their contract inline (§spec:self-contained-conventions).

Rejected alternatives:

- **Ask the expected project size during `/compose:discover`.**
  Rejected: the estimate is the input that fails, and the principles
  cost too little to gate.
- **Fixed mechanisms for every project.** Rejected: a mandated
  structure is wrong for some languages and domains, and the tests
  already hold the principles without it.
- **Full DDD or Clean Architecture for every project.** Rejected:
  bounded contexts and aggregates add ceremony that a small project
  never repays. They stay behind a named constraint.
- **Leave the choice to the greenfield architecture proposal.**
  Rejected: that proposal runs once per project and binds no later
  batch.

Tradeoffs accepted:

- A small tool carries interfaces and a composition root it may never
  need.
- `/compose:plan` asks one more question when it first writes
  `§spec:architecture`.
- Brownfield projects accumulate a list of failed tests until migration
  workstreams land.
- Without a dependency checker for the language, the
  dependency-direction test rests on review.

## Debt paydown §spec:debt-paydown
*Status: complete*

Theory owns this section's behavior (§spec:theory): the adopter's record is
`PRACTICES.md`, and `/theory:record` and `/theory:audit` write it.

A brownfield codebase built through the pipeline accumulates debt
unless the pipeline itself pays it down. The pipeline's users ask for
features; they do not ask for a security audit, an architecture
pass, or a fix to a red test they did not write
(§req:problem-statement). Every quality check runs on a batch's diff,
and every roadmap item traces to a feature spec gap, so debt outside
the diff is recorded and then never scheduled. The pipeline therefore
keeps a debt ledger that CI refuses to let grow, pays it down in
the code each new feature is about to change, stops feature work while
the trunk is red, and tells the user in plain language where the
codebase stands. §req:success-criteria §req:quality-attributes

### Debt ledger and ratchet §spec:debt-ratchet

The debt ledger has two parts:

- **Counted debt:** the known violations each checker the project runs
  records in its own baseline, committed in that tool's format (for
  example ESLint's `eslint-suppressions.json`, dependency-cruiser's
  known-violations file, basedpyright's `.basedpyright/baseline.json`,
  or import-linter's `ignore_imports`). `§spec:architecture` names each
  checker and where its baseline lives.
- **Recorded gaps:** debt no tool baselines, listed in
  `§spec:architecture` with its location and the consequence of
  leaving it: each architecture baseline failure
  (§spec:architecture-baseline) in a language with no dependency
  checker, each open audit finding, and each skipped test with the
  reason it is skipped.

Observable behavior:

- The project's CI runs every baselined check, so a new violation
  fails CI for any commit, made through the pipeline or not. A
  pre-commit hook may run the same checks earlier; CI is the gate.
- Where a checker reports baseline entries that no longer match a
  violation, CI fails on them, so fixing a violation also shrinks the
  baseline. Where it does not, the batch that fixes a violation
  removes its entry from the baseline in the same branch.
- A baseline grows only when a checker or rule is added or tightened,
  and that change states the new entries.
- A repository with no baselined checker for its language gains one
  through a preparatory workstream (§spec:preparatory-refactoring)
  that installs the checker, writes its first baseline, and adds the
  CI step.
- A skipped test with no recorded gap is a review finding.

*Why* the tools' own baselines: each checker already records its
known violations and fails only on new ones, which is the ratchet. A
pipeline-owned count would copy each tool's verdict and drift when the
tool changes how it counts. *Why* CI as the gate: it is deterministic,
and it covers every commit, including those made outside the
pipeline. `/conduct:next` adds no comparison of its own, because it
already runs CI before the PR opens. *Why* the setup is a workstream:
the checker depends on the language, so `/notation:init` stays
language-agnostic and the project's first preparatory workstream does
the setup.

### Preparatory refactoring §spec:preparatory-refactoring

When `/compose:roadmap` slices a spec section into workstreams, it
reads the recorded gaps and baseline entries located in the code the
section changes. When any exist, the section gains one preparatory
workstream at its head, and the section's first feature workstream
depends on it, so vertical-first selection
(§spec:vertical-first-batch-selection) carries the paydown on the
chain to the surface. The workstream cites §spec:debt-paydown and
names the gaps it closes; its `**Verify:**` criteria are the removed
baseline entries and the closed gaps.

- A preparatory workstream holds what fits in one batch alongside the
  section's first feature workstream. Gaps beyond that stay in the
  ledger for the next section that touches the code.
- When closing a gap would change a contract with outside consumers,
  or the gaps in the area exceed one workstream, `/compose:roadmap`
  presents the choice to the user with a recommendation. Under
  `--unattended` it takes the workstream as capped and leaves the
  rest in the ledger.
- The Boy Scout Rule in the batch agent protocol stays file-scoped;
  preparatory refactoring is the section-scoped paydown.

*Why* in the area the feature touches: debt costs the most where the
next change lands, and paying it there makes that change cheaper,
which is "make the change easy, then make the easy change" (Beck;
Fowler, "preparatory refactoring"). Code nobody is changing costs
little to leave. *Why* one workstream per section: it bounds paydown
to a predictable cost per feature, and the debt in an area shrinks
each time a feature returns to it.

### Red trunk stops the line §spec:red-trunk-stops-the-line

Before selecting workstreams, `/conduct:next` reads the conclusion of
the latest CI workflow run on `$trunk` through the GitHub Actions API.
When that conclusion is a failure, the batch is a repair batch: it
restores a green trunk, and no feature workstream dispatches until a
repair PR merges. When the conclusion cannot be read, `/conduct:next`
runs the CI command against `origin/$trunk` locally instead.

A failing test in a batch is evidence. The batch fixes the code under
test, or corrects the test when the test itself is provably wrong; it
deletes a test only when the behavior it covers was removed on
purpose. Because the trunk is green when a batch starts, every failure
in the batch is the batch's own, and "pre-existing" does not apply.

*Why* stop the line: in a repository built through the pipeline,
every failure on the trunk came from an earlier batch. Building on a
red trunk hides each new regression behind the existing noise, and
the failures outlast every batch that could have fixed them.
*Why* the Actions API: it reports the same workflow conclusions as
the Checks API and is readable with a fine-grained token.

### Audits §spec:debt-audits

`/compose:plan` audits the codebase for architecture baseline
failures and security findings, and records each finding as a gap in
`§spec:architecture`.

- The audit covers the whole repository when `§spec:architecture` is
  first written, and again whenever `/compose:plan` runs with no
  sections left in ROADMAP.md. Otherwise it covers the code the new
  spec sections change.
- A security finding an attacker can reach goes to the user at once
  as a decision, and `/compose:roadmap` places its fix ahead of
  feature sections.

*Why* in `/compose:plan`: planning is where features enter, so audits
keep pace with the code's growth without a counter or a schedule. The
gaps belong in SPEC.md, which `/compose:plan` owns, and
`/compose:roadmap` turns them into work. *Why* the whole repository
at an empty roadmap: a finished roadmap is a natural milestone, and
area-scoped audits alone never revisit code no new feature touches.

### Reporting §spec:debt-reporting

The user hears about debt in plain language, as consequences rather
than principles (§req:quality-attributes, approachability):

- When `/compose:plan` first writes `§spec:architecture` in a
  brownfield repository, it summarizes the largest gaps in chat: what
  each one makes slow or fragile, and the paydown it recommends. For
  example: "The app reaches the database from 14 places, so each
  change to stored data risks breaking one of them. One batch puts
  that in one place."
- Every PR body from `/conduct:next` carries one debt line: the
  number of baseline entries on the trunk and on the branch, and the
  gaps the batch closed. The line reports; it does not gate.
- Each `/compose:plan` run states the number of baseline entries and
  recorded gaps, and the change since its previous run.

*Why* tell the user: a user who cannot read the code cannot see the
debt, and a codebase that quietly degrades fails
§req:success-criteria however well each batch works. *Why*
consequences: the user decides by what the debt costs them, not by
the principle it breaks.

Rejected alternatives:

- **Paydown only on request.** Rejected: the users the pipeline serves
  never request it (§req:problem-statement), so the debt only grows.
- **A fixed share of every batch.** Rejected: a rate has no link to
  where the debt causes harm. It either pays down code nobody is
  changing or starves the area the next feature needs.
- **A whole-repository cleanup batch.** Rejected: it produces a
  horizontal batch with no surface to verify, and a diff too large to
  review.
- **A ratchet without paydown.** Rejected: it stops growth but leaves
  every existing gap in place indefinitely.
- **A whole-repository audit per batch.** Rejected: the cost recurs on
  every batch, and most batches change a small area.

Tradeoffs accepted:

- A section whose area has debt delivers its first visible feature
  one workstream later.
- Audits in `/compose:plan` cost agent time on every planning run, and
  a whole-repository audit costs more.
- The ratchet can block a batch on a warning that a new dependency
  version introduces; the batch fixes it, or the user agrees to add it
  to the checker's baseline.
- A checker that does not flag stale baseline entries relies on the
  batch to remove them, so its baseline can lag behind the code.

## Direct spec delivery §spec:direct-spec-delivery
*Status: complete*

A spec section small enough to land as one PR goes from SPEC.md to a
PR without a ROADMAP.md entry: `/conduct:next §spec:<slug>` dispatches
one batch whose work is that section. ROADMAP.md remains the path for
work that spans several PRs, needs ordering across sections, comes
from triage with no spec section, or runs in an unattended
`/conduct:orchestrate` loop. §req:quality-attributes (proportionality)

Observable behavior:

- `/conduct:next §spec:<slug>` reads the section from the trunk's
  SPEC.md and dispatches a batch with it as the target. It refuses a
  slug with no heading and a section already `complete`.
- The batch takes the section's observable behavior as its acceptance
  criteria, sets the section's status line to `complete` in the same
  branch, and runs the same gates as any batch (§spec:simplify-gate,
  §spec:pre-pr-review-gates, §spec:red-trunk-stops-the-line).
- The PR body cites the slug and lists the observable behavior as a
  checklist.
- When the batch finds the section does not fit one PR, it changes
  nothing and reports that the section needs `/compose:roadmap`.
- `/compose:plan` names the delivery path for each section it writes:
  `/conduct:next §spec:<slug>` for a section that fits one PR,
  `/compose:roadmap` otherwise.

*Why*: for a section that lands as one PR, a roadmap entry repeats the
spec. Its workstream is the section, and its `**Verify:**` block
restates the section's observable behavior, which was already written
before implementation (§req:success-criteria). The extra command and
the extra file to keep current cost more than they protect. The PR
still traces to a spec section, so auditability holds
(§req:quality-attributes).

*Why* the planner chooses and the batch checks: whether a section fits
one PR is a judgement, not a count, so `/compose:plan` makes the call
where the design context is, and the batch agent's refusal catches a
misjudged section before any code changes. This mirrors the
backpressure `/compose:plan` applies toward `/compose:discover`.

Rejected alternatives:

- **Always go through ROADMAP.md.** Rejected: for single-PR work it is
  ceremony that repeats the spec.
- **A size threshold (files, lines, workstream count).** Rejected: no
  count predicts reviewability, and a threshold invites splitting a
  coherent change to fit under it.
- **Drop ROADMAP.md.** Rejected: multi-PR ordering, triage routing,
  and unattended loops still need a durable queue.

Tradeoffs accepted:

- A section the planner misjudges costs one refused dispatch before
  it goes through `/compose:roadmap`.
- `/conduct:orchestrate` loops only over ROADMAP.md, so directly
  delivered sections run one `/conduct:next` at a time.

## Section delivery §spec:section-delivery
*Status: complete*

A ROADMAP section is the unit a person reviews, and a batch is the unit
agents build and review. Every batch in a section lands on one section
branch, and one PR per section carries the section to the trunk. The
person reviews that PR once, after the section's surface workstream lands
and its `**Verify:**` criteria are checked. §req:review-at-human-scale
§req:humans-steer-agents-build

Observable behavior:

- The first batch of a ROADMAP section builds from `origin/$trunk`. When
  it lands, it creates the section branch, named `<type>/<section-slug>`
  after the section's `§road:` slug, and the dispatch layer opens a draft
  PR from it to the trunk.
- Each later batch in the section builds from the section branch's head
  with `origin/$trunk` merged in. The dispatch layer names the refs to
  merge, and the batch agent merges them as its first commit, so the
  batch builds on the current trunk, CI checks the merged tree, and the
  gates review any conflict the merge resolved.
- The batch agent returns a pushed batch branch. The dispatch layer runs
  the gates against the batch's diff, from its merge commit or the
  section branch's head: `/simplify`, `/security-review`, `/code-review`,
  then CI. When they pass, it fast-forwards the section branch to the
  batch's head and deletes the batch branch. A batch's delivery is
  complete when the section branch advances and the section PR records
  the batch (§spec:batch-delivery).
- A `/code-review` finding the dispatch layer judges real is fixed before
  the section branch advances. A finding it judges a false positive or a
  matter of taste goes into the section PR's open decisions, with the
  reason.
- After each batch, the dispatch layer rewrites the section PR body: the
  workstreams landed, each batch's gate results, the debt line
  (§spec:debt-reporting), and one list of open decisions, each with a
  recommendation (§req:unattended-judgement). A change that is costly to
  undo heads that list.
- When the section's last workstream lands, the dispatch layer checks
  each `**Verify:**` criterion against the running system, records the
  evidence in the PR body, and marks the PR ready for review. A criterion
  it cannot check stays unchecked with the reason, and the PR stays a
  draft.
- The section PR's title is a conventional commit whose type is the
  highest-impact type among the section's commits, with `!` when any
  commit is breaking (§spec:release-automation-options).
- The section branch advances only on a green build, so its head is
  always green. A red trunk still stops the line: a repair batch targets
  the trunk through its own PR (§spec:red-trunk-stops-the-line).
- A section that depends on a section still awaiting review builds from
  that section's branch, and its PR names the PR it follows. Stacks form
  per section (§req:review-not-idle).
- `/conduct:orchestrate` dispatches batches into a section until its PR
  is ready for review, then moves to the next section it can start.
- A spec target (§spec:direct-spec-delivery) and a repair batch each
  deliver one PR, because each is already one reviewable unit.

*Why* the ROADMAP section: every section ends in a surface workstream
(§spec:vertical-first-batch-selection), so it is the smallest unit whose
behavior a person can exercise. A batch inside a section is a step toward
that surface, and a batch PR asks a person to judge a step they cannot
exercise.

*Why* agents review each batch and a person reviews each section: review
accuracy falls as a diff grows, and an agent reviewer can spend attention
on every small diff. A person reviews behavior, and behavior grows with
the feature, not with the number of batches it took.

*Why* `/code-review` becomes a gate: §spec:pre-pr-review-gates keeps it
advisory because a person reads each PR. With no person reading batches,
an advisory review is a skipped review. Sending a false positive to the
open decisions, instead of blocking on it, keeps an unattended loop
moving.

*Why* merge the trunk into the section branch instead of rebasing: a
rebase rewrites commits the draft PR already shows and later batches
built on. The squash at merge keeps the merge commits out of the trunk's
history.

*Why* the batch agent makes the merge: a merge pushed to the section
branch ahead of the batch would advance the branch without a green build.
Inside the batch, the merge passes the gates and CI before the branch
moves, and a conflict reaches the agent that is about to build on it.

Rejected alternatives:

- **Agents merge each batch PR to the trunk.** Takes the person off every
  change. Deferred, not dropped: it needs a reviewer independent of the
  author's model (§req:safe-pr-delivery), automatic revert of a change
  that turns the trunk red, and a narrower human-in-the-loop constraint
  (§req:constraints). Section delivery holds without any of them.
- **Keep batch PRs and add a command that collapses a stack.** Automates
  the workaround, but keeps a PR per batch that nobody reads, each still
  triggering CI runs and notifications.
- **Batch PRs that target the section branch, merged by the agent.**
  Gives each batch a PR page for its review record. Rejected: the record
  fits in the section PR body, and a PR per batch doubles the GitHub
  objects the loop manages.
- **A merge queue.** Orders merges to the trunk, but each entry still
  waits on a person's approval.
- **A release as the review unit.** A release spans several features, so
  one rejected feature holds back every other.

Tradeoffs accepted:

- The trunk receives one squash commit per section, so a bisect on the
  trunk resolves to a section. Batch commits survive in the merged PR.
- A section PR's diff is large. The person reviews behavior and open
  decisions, and the diff serves agents and curious readers.
- A rejected section wastes every batch in it, where batch review would
  have caught a wrong turn earlier. The draft PR is visible throughout,
  so a person can step in at any batch.
- Merging the trunk into a long-lived section branch can conflict. The
  batch agent resolves the conflict by hand before its work begins.

## Development principles §spec:development-principles
*Status: not started*

Theory owns these principles (§spec:theory): `/theory:baseline` carries
their text in place of the fragment named below.

Review gates keep catching the same agent habits: guards for cases nobody
has seen, checks for conditions the system cannot decide, invented
formats where a standard fits, re-derived copies of a tool's verdict, raw
logs handed to a person as a checkpoint, interface copy that explains the
implementation, bugs left in code the batch already changed, and
dependencies pinned to keep CI green (#238). Each review rediscovers them,
because no stated principle names them. §req:development-principles

The principles live in one fragment, `fragments/development-principles.md`,
assembled into the batch agent protocol, `/compose:review`, and the gate
instructions in `/conduct:next` (§spec:plugin-packaging). Each carries a
name a finding cites:

1. **Proportionate defenses.** A check guards a failure mode that is
   likely, observed, or catastrophic, and the system decides it from
   information it holds when the check runs. A check that needs facts
   outside the system, such as user intent or the behavior of a system the
   project doesn't control, is out of bounds.
2. **A failing test is evidence.** A test changes only when it is
   provably wrong: it contradicts the requirements or the spec, covers
   behavior removed on purpose, or fails from its own setup. A real bug the
   batch cannot fix keeps its test red and becomes an open decision.
3. **Boring edges, novel core.** Formats, protocols, API shapes and
   config files adopt the widely used standard where it fits. A divergence
   names the requirement the standard cannot meet.
4. **Spend cheap time to buy expensive time.** A person receives a
   decision, not a dataset: destructive operations flagged, failed checks
   listed, the whole readable in minutes with pointers to the detail. A
   full log, plan or diff is not a checkpoint.
5. **Don't rebuild what others maintain.** Code reads a provider's own
   verdict (an exit code, a health endpoint, a dry-run result) and does not
   re-derive it from the provider's data.
6. **Interface copy is product.** Copy states what an action does, in the
   user's terms. How the system works goes in the commit or PR body.
7. **Fix bugs in code you're already changing.** A bug in files the batch
   touches is the batch's to fix, test-first, when the right behavior is
   unambiguous and the fix changes no contract with outside consumers.
   Otherwise it becomes an open decision.
8. **Ship on current dependencies.** Versions come from the registry or
   the tool, not from memory. Breakage from an upgrade is part of the work,
   and the batch adapts the code. A held version carries its reason, an
   upstream link and an exit condition beside the pin.

Where two principles meet, one governs:

- An upgrade that breaks a test: *a failing test is evidence* governs. The
  batch adapts the code; it neither pins the dependency nor loosens the
  test.
- A missing check in code the batch touches: *proportionate defenses*
  governs. A missing defense is not a bug.
- A standard format for data a provider already judges: *don't rebuild
  what others maintain* governs. The code reads the provider's verdict.

Observable behavior:

- The batch agent follows each principle. Its report names any principle
  it set aside, and why.
- `/compose:review` and the `/code-review` gate in `/conduct:next` name
  the principle in each finding they raise against one.
- The Quality Gate's test rules and the Boy Scout Rule in the batch agent
  protocol refer to the fragment, so each rule has one home.
- A section's first batch moves every dependency, toolchain file, CI
  action and container image to its latest stable release at least three
  days old, before any workstream, in its own commit. A security fix skips
  the wait. The lock stays and moves forward. The section PR body lists
  the moves, what each major version changed and how the code adapted, and
  each hold.
- A version is held only for a security risk, a critical bug with no
  workaround, or a constraint REQUIREMENTS.md states.
- The Dependabot config `/notation:init` scaffolds waits three days
  before proposing a release, matching the batch.

*Why* a fragment with named principles: every command that writes or
judges code needs the same text, and a cached plugin cannot read a
sibling's files (§spec:self-contained-conventions). A finding that names
the principle it cites can be argued with; a finding that cites taste
cannot.

*Why* the first batch of each section moves dependencies: section
delivery makes the section the unit that reaches the trunk
(§spec:section-delivery). One batch per section owning the upgrade keeps
lockfile edits out of later batches, and lands each upgrade where the
section's gates and its reviewer see it.

*Why* the batch upgrades instead of leaving it to Dependabot: a
Dependabot PR waits for a person, and a solo user doesn't see dependency
drift until a security fix needs a jump across several majors.

Rejected alternatives:

- **The principles in the simplify gate's instructions only.** Rejected:
  the batch agent would keep writing the habits, and the gate would remove
  them batch after batch.
- **An upgrade in every batch, as #238 proposes for every PR.** Rejected:
  under section delivery, later batches would churn the lockfile for
  little gain. Once per section keeps the cadence and the cost
  predictable.

Tradeoffs accepted:

- A section's first batch carries the upgrade work, and a breaking major
  can slow the section until the code adapts.
- Principles stated in prose rest on the reviewer's judgement where no
  checker covers them.

## Quality baseline §spec:quality-baseline
*Status: not started*

Theory owns this section's behavior (§spec:theory): `/theory:baseline`
carries the principles in place of the fragment named below, and the
adopter's record is `PRACTICES.md`, which `/theory:record` and
`/theory:audit` write.

The architecture baseline holds a system's structure from its first
commit (§spec:architecture-baseline). Nothing holds how the system
fails, runs, grows, changes its data, treats its consumers, is tested,
serves people with disabilities, or resists attack. A small project used
to skip these because the effort outweighed the risk. Agents make the
effort small, attackers' agents scan every reachable system, and one
person now ships without the roles that carried these concerns.
§req:quality-beyond-architecture §req:automated-attackers

The quality baseline is nine principles in the architecture baseline's
shape: each carries an observable test, which review checks, and a
default mechanism, which the project may replace. The canonical text
lives in `fragments/quality-baseline.md`, assembled into the same
commands as the architecture baseline (§spec:plugin-packaging).

| # | Principle | Test | Default mechanism |
| --- | --- | --- | --- |
| 1 | Fail explicitly at the edge | Every call to an external system has a timeout and a stated failure behavior; an adapter rejects malformed input with an error the caller can act on; a retry targets only an idempotent operation | Typed errors at adapters, timeouts set at the composition root, bounded retry with backoff |
| 2 | Make the running system observable | Each entry point logs structured events carrying a request or job id; each failure logs its cause; a long-running service exposes a health check | The ecosystem's structured logger configured at the composition root; a health endpoint or command |
| 3 | Hold stated performance targets | Each performance target in REQUIREMENTS.md has a benchmark or load test in CI; no request path reads an unbounded collection | A benchmark per target with a budget; a limit on every list read |
| 4 | Know the code you run | A lockfile pins every dependency; CI audits dependencies for known vulnerabilities; each added dependency exists under its claimed name in its claimed registry | The ecosystem's lockfile; osv-scanner or the ecosystem's audit in CI; a registry lookup before each add |
| 5 | Change stored data deliberately | Each schema change ships as a versioned migration, tested against data of the previous shape; each stored personal field has a recorded retention and access rule | The stack's migration tool; a data inventory in `§spec:architecture` |
| 6 | Keep promises to consumers | Each published interface (API, CLI, file format, library API, event) has a contract or snapshot test that fails on a breaking change, and a breaking change carries `!` | Snapshot or contract tests; conventional-commit breaking markers feeding semver |
| 7 | Test each risk at its level | Each spec section's observable behavior has an acceptance test through the surface; domain logic has unit tests on plain values; each port has a contract test its fake and its adapter both pass | That three-level shape |
| 8 | Build surfaces everyone can use | Each user interface passes an automated accessibility check in CI and works from the keyboard alone | axe-core or an equivalent in UI tests, against WCAG 2.2 AA |
| 9 | Expose the least, trust no input | Each outside input and each permission the system holds is listed in `§spec:architecture`, and each permission is the least its feature needs; no secret is committed; a reachable service meets OWASP ASVS level 1 | Validation at adapters (architecture principle 5); secret scanning and a static analyzer in CI; the ASVS level 1 checklist recorded per service |

Observable behavior:

- `/compose:discover` asks about these qualities in terms of
  consequences, and records the answers in the requirements' quality
  attributes. Its questions include: "What happens if this is down for an
  hour?", "Who uses what this produces, and what breaks for them if its
  shape changes?", "What do you keep about people, and for how long?",
  "How much use do you expect in a year?", "Can anyone on the internet
  reach this?", and "Does anyone with a disability need to use it?".
- `/compose:plan` records each principle in the project's
  `§spec:architecture` section, beside the architecture principles: the
  mechanism and how its test is enforced, or "not applicable" with the
  reason, such as no user interface or no stored data.
- A requirement stronger than the baseline, such as an uptime target or
  ASVS level 2, records the heavier mechanism and the requirement that
  drives it.
- Accepting less than a principle records the consequence in the user's
  language and the user's agreement. Under `--unattended`,
  `/compose:plan` applies the default and never accepts less.
- The batch agent writes new code to pass each applicable test.
  `/compose:review` reports each failed test with the principle, file and
  line, and the simplify gate reverts a fix that makes the diff fail one
  (§spec:simplify-gate).
- In an existing codebase, each failure becomes a recorded gap or a
  checker's baseline entry (§spec:debt-ratchet), and preparatory
  workstreams pay it down where features land
  (§spec:preparatory-refactoring). A security gap an attacker can reach
  goes to the user at once (§spec:debt-audits).
- A project's first preparatory workstream installs each checker the
  baseline names that CI lacks, such as the dependency audit, secret
  scanning, the static analyzer, and the accessibility check, each with
  its first baseline.

*Why* the architecture baseline's shape: a test makes a principle
enforceable against a diff, and a default keeps the choice free for a
user with no preference. The mechanisms differ by ecosystem; the tests
don't.

*Why* one record in `§spec:architecture`: review, the debt ratchet and
the audits already read that section. A second record would split one
ledger in two.

*Why* questions about consequences: a user who doesn't know the word
"operability" knows what an hour of downtime costs them
(§req:quality-attributes, approachability).

*Why* ASVS level 1 for every reachable service: automated attackers
probe whatever they can reach, so size and obscurity protect nothing.
Level 1 is OWASP's floor for all software, and it can be checked by
testing. Level 2 waits for a requirement that names its constraint.

*Why* "not applicable" differs from accepting less: a CLI with no stored
data has nothing to migrate, and saying so costs the user nothing.
Accepting less leaves a risk in place, so it needs the user's agreement.

Rejected alternatives:

- **Fold the principles into the architecture fragment.** Rejected: it
  doubles the text every command carries, and mixes structural rules with
  operational ones.
- **A separate adopter record, `§spec:quality`.** Rejected: two ledgers
  for review and the debt ratchet to read.
- **Scale the baseline by the project's expected size.** Rejected: the
  estimate is the input that fails (§spec:architecture-baseline).
- **ASVS level 2, or a full threat model, for every project.** Rejected:
  ceremony a small reachable tool doesn't repay. The lightweight threat
  check in `/compose:plan` stays.

Tradeoffs accepted:

- Every project carries structured logging, timeouts and contract tests
  from its first commit.
- A project's first preparatory workstream grows by the checkers it
  installs, and their false positives start as baseline entries.
- An automated accessibility check finds only part of what a person
  would. The keyboard check rests on the batch agent's judgement.

## Untrusted text reaching agents §spec:untrusted-agent-input
*Status: not started*

Pipeline agents read text that anyone can write: issue bodies, PR
comments, dependency source and READMEs, fetched web pages, and CI logs
from forks. Any of these can carry instructions. Triage treats issue
bodies as data (§spec:issue-triage), but no other command has a rule.
§req:automated-attackers

Observable behavior:

- Each command that reads outside text names those sources in its
  instructions and treats them as data. An instruction found there
  changes no plan, file, command or git operation unless a person or a
  project rule backs the action. A project rule is the governance
  documents, the project's agent instructions, or the command itself.
- When an agent finds such an instruction, its report quotes the line
  and its source, and the dispatch layer lists it in the PR's open
  decisions.
- The batch agent adds a dependency only after a registry lookup
  confirms the name exists, the source matches, and no known
  vulnerability applies. Its report records the lookup (quality baseline
  principle 4).
- The batch agent runs no install script or command taken from a
  dependency's documentation or an issue unless a project rule backs it.
- A command that passes outside text to a shell passes it through a file
  or an environment variable, never interpolated into the command line.

*Why* a rule for every source, on top of the sandbox: the sandbox limits
what a hijacked agent can do in the session. It doesn't stop the agent
from writing an attacker's change into a PR that someone then merges.

*Why* report an injection instead of ignoring it: an attempt is evidence
that someone targets the project, and a person should know.

Rejected alternatives:

- **Filter suspicious text before agents read it.** Rejected: no
  detector decides reliably whether text is an injection, so the filter
  fails the decidability test of *proportionate defenses*
  (§spec:development-principles).

Tradeoffs accepted:

- A legitimate install step from a dependency's documentation waits for a
  person or a project rule.

## Repeatability in discovery §spec:determinism-discovery
*Status: not started*

An agent can implement a behavior as code or as a model call at run time.
Code repeats, can be tested before it ships, and costs nothing extra per
run. A model call adapts to cases nobody wrote down, but its answer can
vary and each run costs time and money. Which fits depends on whether the
user relies on repeated results, and discovery doesn't ask.
§req:determinism-need

Observable behavior:

- `/compose:discover` asks two questions about each behavior where a
  model call is a plausible implementation: "If you give it the same
  input tomorrow, does it have to give the same answer?" and "Will you
  need to reproduce or explain a past result later?" It records each
  answer beside the behavior: repeatable, reproducible, or variation
  accepted, with the bounds the user gives.
- `/compose:plan` implements a repeatable or reproducible behavior as
  code with tests. A model call it keeps on that path, such as drafting
  text a person then edits, is named with the reason the result stays
  repeatable.
- Where variation is accepted, the spec section states where a model runs
  at run time and what bounds its output: schema validation, a fixed set
  of outcomes, or a person's review. Where the behavior also needs to be
  reproducible, the system records the input, the model version and the
  output.
- `/compose:review` reports a run-time model call on a path the
  requirements mark repeatable.

*Why* ask about consequences: asked "do you care about determinism?",
everyone says yes. Asked whether tomorrow's answer has to match today's,
a user can say no.

*Why* record the answer per behavior: one product often holds both
kinds, such as a repeatable invoice total beside a summary that may vary.

Rejected alternatives:

- **Code by default for everything.** Rejected: it gives up adaptation
  where the user wants it, such as classifying free text.
- **A model call by default where one fits.** Rejected: the result can't
  be tested ahead of time, and the user finds the variation in use.

Tradeoffs accepted:

- Discovery asks up to two more questions per behavior.

## Package extraction §spec:package-extraction
*Status: not started*

Splitting a codebase into packages before anything reuses them adds
seams that every change has to cross. Leaving a reusable part inside one
project means the next project copies it, and the copies drift. Nothing
in the pipeline notices when a part becomes reusable.
§req:reusable-extraction

Observable behavior:

- The `/compose:plan` audit (§spec:debt-audits) lists extraction
  candidates in `§spec:architecture`. A candidate is a module group that
  imports none of the project's domain types or adapters and that two or
  more other module groups import, or a module the user says another of
  their projects copies.
- `/compose:plan` presents each new candidate to the user once, in terms
  of consequences, with a recommendation. For example: "The date parsing
  is used by billing and by reports, and knows nothing about either. As
  its own package it gets its own tests and version, and your other
  projects can use it." The user accepts, declines, or defers. A declined
  candidate comes back only when a new consumer appears.
- A module with one consumer is never proposed.
- An accepted extraction becomes a ROADMAP section. Its batches move the
  module into `packages/<name>` as a workspace package with its own
  manifest, tests, CI job and release component, and point each consumer
  at the package. The package's public surface is what its consumers
  used.
- Publishing the package, or moving it to its own repository, is the
  user's choice. `/compose:plan` offers it with what each costs to
  maintain: security fixes, issues, and the compatibility promises of
  quality baseline principle 6. The user creates the repository or the
  registry account, and the pipeline does the rest.
- Each `/compose:plan` run reports how many module groups each recent
  section touched. A rising count marks code that is getting harder to
  change, and the plan names the coupling behind it.

*Why* a workspace package in the same repository: agents don't create
repositories, release-please versions several packages from one
repository, and the move stays easy to reverse.

*Why* wait for a second consumer: with one consumer, nobody knows which
surface a package needs. A second consumer shows it.

Rejected alternatives:

- **A separate repository for each package by default.** Rejected: every
  extraction would wait on a person to create the repository.
- **Extract by size.** Rejected: a large module with one consumer gains
  nothing from a package boundary.

Tradeoffs accepted:

- Workspace tooling differs by ecosystem, so the first extraction in a
  project also sets up its workspace.
- The release configuration grows by one component per package.

## Agent merge §spec:agent-merge
*Status: not started*

Section delivery cut a person's review to once per section
(§spec:section-delivery). The person still merges every section PR,
although most sections hold no decision that is costly to undo, and
reviewing those only confirms evidence an agent already checked. The
person's attention belongs on decisions and on what the product does.
§req:humans-steer-agents-build §req:review-at-human-scale
§req:safe-pr-delivery

A section PR merges without a person when the project has opted in and
all of these hold:

- Every `**Verify:**` criterion is ticked, with evidence.
- No open decision is marked costly to undo.
- An independent reviewer, running a different model from the author's,
  reviewed the whole section and its evidence, and left no unresolved
  finding.
- CI is green on the section branch merged with the current trunk, and
  the trunk is green.

Observable behavior:

- A change is costly to undo when it changes stored data, changes an
  interface outside consumers use, takes an action that leaves the system
  (a message, a payment, a write to another system), or changes the
  security surface or the permissions the system holds
  (§req:unattended-judgement). Mechanical signals mark it whatever the
  agent's own tag says: a migration file, a changed contract test
  snapshot, a `!` commit, a changed input or permission inventory, or a
  new outside integration.
- A section with any costly change waits for a person, and its PR body
  heads the decisions with that change.
- The independent reviewer is configured per project. The default is the
  Codex CLI when it is installed (§spec:codex-support). When no
  independent reviewer is available, agent merge stays off.
- When the trunk's CI turns red after an agent merge, `/conduct:next`
  reverts that merge before any other work, then dispatches a repair
  batch for the reverted section (§spec:red-trunk-stops-the-line).
- With release-please, the release PR stays a person's gate before
  anything reaches users. With flywheel, each agent merge releases, so
  `/compose:plan` recommends release-please when a project opts in to
  agent merge (§spec:release-automation-options).
- A person steers through the governance documents, the section PR's
  decisions and evidence, `/conduct:review`'s checkout for exercising a
  feature, and the release PR. No step asks a person to read a diff or
  run a git command.
- `/compose:plan` records the opt-in and the reviewer in
  `§spec:architecture`, and each run reports the sections merged without
  a person since the last run.

*Why* mechanical signals over the agent's tag: an agent that classifies
its own risk vouches for itself. Commit-type risk tiers in YOLO mode
share that weakness (§spec:yolo-mode). A migration file is a fact.

*Why* a reviewer on a different model: reviewers drawn from the author's
model share its blind spots (§req:safe-pr-delivery). Codex support
already exists, so it is the reviewer at hand.

*Why* revert first: the revert of a code merge is cheap and exact, and it
restores a green trunk at once. Costly changes never merge without a
person, so a revert never has to undo stored data or an outside action.

*Why* opt-in: agent merge narrows the human-in-the-loop constraint
(§req:constraints), and each project's owner decides whether to accept
that.

Rejected alternatives:

- **Merge by commit type.** Rejected: the agent picks its own commit type.
- **Merge every section.** Rejected: it takes the person off the
  decisions that are costly to undo.
- **A cold reviewer on the author's model.** Rejected: it shares the
  author's blind spots.

Tradeoffs accepted:

- A costly change that no mechanical signal catches, and the agent fails
  to tag, can merge without a person. The release PR is the backstop.
- The independent review costs another model's time on every section.
- A project without Codex installed keeps merging by hand.

## Batch agent is a fan-out leaf §spec:batch-agent-leaf
*Status: complete*

The batch agent dispatched by `/conduct:next` returns a pushed branch; the
dispatch layer runs the review gates (`/simplify`, `/security-review`, then
`/code-review`) in the main session and lands the batch (§spec:section-delivery).
Gates do not run inside the batch agent. The
constraint is **turn survival**, not delegation capability: a *reporter* Skill —
one whose deliverable is a findings report (`/security-review`, default
`/code-review`) — intermittently ends the invoking agent's turn at completion, so
any later phase (fix-up, delivery) silently never runs (the #165/#171 stall). An
*actuator* Skill (`/simplify`) mutates and continues, so it does not end the turn.
The main session is not immune: a reporter Skill invoked inline there ends the
orchestrator's turn the same way, and an interactive session then waits for the
person (observed in `/conduct:next`, 2026-12). So each reporter gate runs in a
worker, a forked Skill or a sub-agent that invokes it, and its findings return to
the dispatch layer as a result. A turn that ends inside the worker is its normal
completion, and the dispatch layer carries on.

The batch agent is a fan-out *leaf* by design, not by incapacity: it executes its
workstreams inline in one warm turn. It *can* spawn sub-agents, but vertical-first
selection (`§spec:vertical-first-batch-selection`) makes each batch a dependency
chain with no available parallelism to exploit.

### The dispatch layer is the orchestrator

Review and delivery run at the `/conduct:next` dispatch layer in the main session,
not in the batch agent — the locus that survives a reporter Skill's turn-end and
keeps the harness-assumption surface smallest (above). The dispatch layer is the
orchestrator of work, review, and delivery, not a thin selector.

### Observable behavior

- **The batch agent executes inline and returns a branch.** It plans, implements,
  and verifies its workstreams sequentially in its own turn, spawning no
  sub-agents. Its completion signal is a pushed branch and a status report, not a
  PR.
- **Review gates run at the dispatch layer as Skills.** After the batch agent
  returns, the dispatch layer runs `/simplify`, `/security-review` and
  `/code-review` as Skills.
  The main session has a session loop, so a Skill returns control rather than
  ending the turn, and the Skills run at full fidelity — `/simplify`'s own
  parallel review agents fan out. The reviewers are cold: they did not write the
  code, the property a gate exists to provide.
- **Review and delivery never touch the user's main checkout.** The dispatch layer
  runs the gates and applies fixes against the batch's branch in an isolated
  worktree, preserving worktree-only execution.
- **Delivery runs at the dispatch layer.** Once the gates pass, the dispatch layer
  re-runs CI, removes the shipped ROADMAP workstream, and lands the batch: it
  advances the section branch, or opens the PR for a spec target or repair
  batch. Review precedes landing, so "a batch shall not land with known
  security findings" (`§spec:pre-pr-review-gates`) holds. Every batch ends
  landed or in an explicit failure — the `§spec:batch-delivery` guarantee,
  relocated to the dispatch layer.

### Why the dispatch layer, not the batch agent

Two reasons, in force order:

- **Turn survival.** A reporter gate run in the batch agent risks the intermittent
  turn-end above; in the main session a turn-end is harmless — the loop drives the
  next turn.
- **Assumption minimization.** Dispatch-layer gating depends on one stable harness
  property: the main session survives Skills. The batch agent *could* host the
  gates — sub-agents may spawn sub-agents (Claude Code 2.1.172, up to 5 levels
  deep) and invoke fan-out Skills, and a disposable gate worker can absorb a
  reporter's turn-end because its findings return as the tool result. But that path
  bets on a stack of harness behaviors: sub-agent spawn depth (now documented) plus
  non-isolated worktree sharing and reporter-Skill turn-survival (both still
  emergent and undocumented). That these shift is not hypothetical — sub-agent
  spawning was absent until 2.1.172, which is why the gates ever stalled on the
  prior harness (#165/#171). The dispatch layer trades autonomy for the smallest
  undocumented-assumption surface.

### Why warm worker, cold reviewers

The batch agent stays warm: it carries the plan and integration context across
all phases in one window, so inline sequential work is cheap. The reviewers are
cold by design — independence is the purpose of a review gate, and a reviewer
sharing the author's context cannot supply it. The seam between warm and cold is
the branch the batch agent returns; splitting the worker into cold fragments
would harm the worker and add nothing for the reviewers.

### Why dispatch-layer delivery, not batch-agent delivery

`§spec:batch-delivery` already had the dispatch layer adopt a batch agent's
committed worktree and finish delivery when the agent returned without a PR — a
recovery path from a stall. This section promotes it from fallback to primary: the
batch agent always stops at a returned branch, and the dispatch layer always gates
and delivers. One delivery path, exercised every batch, replaces a primary path
that could not run and a recovery path that ran only on failure. The
hard-completion guarantee is unchanged in force; only its locus moves.

### Rejected alternative: full flatten

Dissolve the batch agent; have the dispatch layer spawn workstream workers and
reviewers directly. Rejected: it fragments the warm worker into cold per-step
boundaries (higher token and latency cost), moves integration churn into the
interactive session the batch agent exists to isolate, and distributes the
recovery anchor across many worktrees. Its sole gain is workstream parallelism,
which vertical-chain selection is built not to produce. Revisit only if batch
selection changes to prefer wide independent sets over vertical chains.

### Deferred alternative: disposable self-gating for autonomous loops

Dispatch-layer gating makes the orchestrator a context accumulator: per batch it
absorbs gate findings, applied fixes, and CI output. For interactive
`/conduct:next` — one batch, a human reviewing the PR — this is fine. For sustained
autonomous loops (`/conduct:orchestrate`, a future `/symphonize:yolo`) it is the
bottleneck: the orchestrator's window fills over successive batches and exhausts,
sooner on sub-1M context windows.

Disposable self-gating removes this: the batch agent runs `/simplify` directly and
delegates each reporter gate to a throwaway sub-sub-agent whose turn-end is benign
(its findings return as the tool result), then delivers its own PR. The
orchestrator sees only the delivered PR and stays flat regardless of batch count —
every task becomes context-disposable, the property sustained autonomy requires.
Validated end-to-end, but deferred: adopt it only when an autonomous mode makes
orchestrator-context exhaustion real and the harness-assumption bet (see *Why the
dispatch layer, not the batch agent*) is accepted. Until then, interactive `/next`
keeps the lower-assumption dispatch-layer gates.

Reported by the maintainer during architecture review, corroborated by an
observed inline-review fallback in a batch run.

## Thin roadmap workstreams §spec:thin-roadmap-workstreams
*Status: complete*

Roadmap workstreams are thin pointers into SPEC.md. A workstream
description is one sentence stating the deliverable and affected
file(s), plus a `§spec:` citation. `**Verify:**` blocks remain at
the section level. Workstream headings use suffix placement
(`### <Title> §road:slug`) per §spec:heading-addressing.

**Why:** verbose workstream descriptions duplicate the spec and
diverge when the spec is updated. The batch agent reads SPEC.md
in Phase 1 — duplicating design context in the roadmap wastes
tokens and creates a second source of truth.

## Roadmap ranking §spec:roadmap-ranking
*Status: in progress*

ROADMAP.md's order is the queue a builder takes from: `/conduct:next`
starts the first section it can start (§spec:vertical-first-batch-selection).
The roadmap command appended new sections at the tail, so the order
recorded arrival and the builder built older work first, including work a
newer spec had changed. The seam sections queued behind nine older
sections, three of which they retarget (#281). §req:value-ordered-work

Every run that adds work to ROADMAP.md ranks the whole roadmap: the
roadmap command (`/compose:roadmap`, and `/conduct:roadmap` once
§spec:document-ownership moves it) and `/compose:triage` when it adds a
workstream.

- A section follows every section it depends on.
- Within that order, a security finding `§spec:architecture` records as
  reachable comes first, and so does a safety hazard REQUIREMENTS.md names:
  a way the product can hurt someone or damage property. Then sections rank by the value REQUIREMENTS.md
  priorities give their outcome, then by how much later work they
  unblock. Ties keep their existing order, so a run that changes nothing
  moves nothing.
- The run reads each queued workstream against the spec as it now stands,
  and retargets, merges or removes a workstream the change makes obsolete
  or wrong.
- The PR body lists each reorder, retarget and removal with its reason.
  It also lists each section newer work outranks, with one line on why
  and a recommendation to keep, promote or cut it. Cutting accepted work
  waits for the person; unattended, the run keeps the section and lists
  it.
- ROADMAP.md records no rank, score or date. Its order is the priority.
- governance-lint fails a `Depends on` that names a workstream listed
  below its dependent, and names both.

*Why* rank at write time: the order is the one priority signal the
builder reads, so `/conduct:next` stays mechanical, and the person
reviews the whole ranking in the PR that changes it.

*Why* sweep the queue on every write: a spec change that lands without
its queue reconciled leaves a builder to build the superseded plan.

*Why* safety ranks with security: harm to a person or to property is the
costliest outcome to undo (§req:unattended-judgement), and a project's
priorities rank features by value without saying that harm comes first.
The roadmap command ranked safety and alarm work first before this
section replaced its rule.

Rejected alternatives:

- **A priority score per section.** Rejected: a second source of truth
  beside the order, which nobody re-scores as understanding changes.
- **Promotion by age.** Rejected: age is not value, and it promotes the
  work most likely to be stale.
- **Ranking inside `/conduct:next`.** Rejected: it hides the judgement
  from review, and puts product judgement in the builder
  (§spec:document-ownership).

## Directory-scoped governance §spec:directory-scoped-governance
*Status: complete*

Governance files scope to the directory subtree they live in. A
SPEC.md in `packages/auth/` governs that subtree; a SPEC.md at the
repo root governs the project as a whole. Any directory containing
SPEC.md is a governance root. Commands resolve governance root by
CWD walk-up (nearest SPEC.md ancestor, repo root fallback). Each
command inlines the resolution algorithm in its governance-root
step; governance-lint enforces the scoping rules.

**Why pull, not push:** packages pull root governance as upstream
context. Push would require root to enumerate packages and
distribute rules — coupling that the monorepo structure does not
mandate. Symphonize stays ecosystem-agnostic (no pubspec.yaml,
package.json, or Cargo.toml awareness).

**Why CWD, not flags:** no `--package` or `--scope` flag exists.
The user `cd`s into the package directory. This mirrors Claude
Code's own directory scoping and preserves single-repo behavior
with zero configuration.

**Why no manifest:** the filesystem is the configuration. Adding a
package means dropping governance files in a directory; removing
means deleting them. No registry to maintain, no sync to drift.

**Why no symphonize-specific lint inheritance:** markdownlint, Vale,
and similar tools already resolve config by walking up the directory
tree. Symphonize delegates to the linter's native scoping.

## Plugin decomposition §spec:governance-schema
*Status: complete*

Symphonize is one repository publishing one plugin marketplace with four
plugins — each independently installable, all sharing one coordinated
version line via the `{plugin}--v{version}` tag convention:

- **notation** — the governance schema the others build on: the structural
  grammar (governance file formats, the `§req:`/`§spec:`/`§road:` slug
  rules, the status-line format, cross-reference rules), the reusable
  `governance-lint.yml` workflow that enforces it, and the `init`
  scaffolder that installs it into adopter repos.
- **compose** — the tastemaking layer ("are we building the right
  thing"): `discover`, `plan`, `roadmap`, `triage`, and the
  correctness/taste half of `review`. It produces the governance
  documents — the *score*.
- **conduct** — the execution layer ("are we building it right"): `next`,
  `orchestrate`, `clean`, and the integration/merge half of `review`. It
  performs the score into landed PRs.
- **symphonize** — the umbrella that composes the layers into the whole
  product: `yolo`, which drives the full pipeline end to end
  (`/compose:plan` → `/compose:roadmap` → `/conduct:next`), and `feedback`,
  the meta command for reporting issues to the symphonize project itself.

§spec:theory adds a fifth plugin, theory, with no dependencies, which
compose and conduct declare.

notation has no dependencies; compose and conduct each declare a plugin
`dependencies` on notation; symphonize declares `dependencies` on compose
and conduct (and notation transitively). All resolve within the one
marketplace, so installing `symphonize` pulls the whole set — the
recommended default. The names follow the product's own metaphor —
**notation ← compose → conduct**, with **symphonize** the verb over all
three: a composer writes the score in a shared notation, a conductor
performs it, and to symphonize is to do the whole work end to end.
§req:modular-adoption

### Notation lives in this repository, not a separate one

Notation is a plugin in this monorepo, not a standalone repository.
Symphonize keeps the `governance-lint.yml` workflow, the grammar it
enforces, and the `init` scaffolder it ships today — they become the
notation plugin rather than moving out. This supersedes §spec:reusable-ci,
§spec:self-contained-conventions, §spec:project-scaffolding, and
§spec:dogfooding: those capabilities are notation's, in-repo.

**Why in-repo, not a separate schema repository:** an earlier design
extracted notation to its own repository to serve generic adopters. The
schema is symphonize-specific — consumed only by symphonize — so that
justification lapsed. Keeping notation in-repo holds compose and conduct's
dependency on it within one marketplace (no cross-marketplace allowlist),
makes a grammar change and its consumers one atomic PR (no cross-repo
drift), and costs only document relocation while notation is unbuilt. If
symphonize ever needs a different schema, it plugs a different notation in
on its own side; that seam stays unbuilt until a second schema exists.

### Why four plugins, one repository

- **Layered, not monolithic:** a team may adopt compose's shaping
  discipline without conduct's agent-swarm execution, or the reverse.
  Separately-installable plugins serve that; one monolithic plugin would
  not. §req:modular-adoption
- **An umbrella, not feature-stuffed siblings:** `yolo` drives the full
  pipeline, so it depends on both compose (`plan`, `roadmap`) and conduct
  (`next`). Housing it in either sibling would couple compose and conduct to
  each other; they are designed as independent peers over notation. A
  separate `symphonize` plugin that depends on both is the only placement
  that keeps the peers uncoupled. It also gives the default adopter — who
  wants the whole product — one thing to install, and gives `feedback`
  (project meta, belonging to no layer) a home.
- **One repository, not four:** notation, compose, conduct, and symphonize
  co-evolve — moving authoring methodology into compose and process
  discipline into conduct touches several, and a grammar change ripples to
  its consumers. One repository makes those changes atomic and shares one
  CI, while the `{plugin}--v{version}` tag convention preserves independent
  installation. Separate repositories would add cross-repo coordination with
  no adoption benefit.

### Where the former CONVENTIONS.md content went

The former shared `CONVENTIONS.md` bundled three contracts the
decomposition separated (the file is deleted):

- **Structural grammar** → notation enforces it; the linter is its
  executable form, so notation ships no per-repo conventions document.
- **Authoring methodology** (declarative spec writing, vertical slicing,
  interview frameworks, compression) → inline in the compose commands
  (`discover`, `plan`, `roadmap`).
- **Process discipline** (branching, commit conventions, quality gate) →
  inline in the conduct commands (`next`, `clean`) and the batch-agent
  protocol.

**Rejected alternatives:**

- **Notation as a separate repository** (the earlier `bug-free-happiness`
  plan). Rejected: the schema is symphonize-specific, so the separate repo
  solves a generic-adoption problem symphonize does not have while adding
  cross-repo dependency machinery and drift surface.
- **compose and conduct in separate repositories.** Rejected: they
  co-evolve and the split refactor touches both; separate repos add
  coordination with no adoption benefit over separately-installable
  plugins in one marketplace.
- **One plugin with grouped commands.** Rejected: it abandons the
  adopt-one-layer-without-the-other goal. §req:modular-adoption

**Tradeoffs accepted:**

- One coordinated version line covers all four plugins — they co-evolve
  in one repo with hard dependency edges, so a release bumps and tags them
  together. Independent *installation* (adopting compose without conduct)
  needs no independent version numbers. §spec:plugin-packaging
- notation welds to symphonize; opening it as a generic governance-doc
  linter later would mean re-extracting it. Accepted given the
  symphonize-specific decision.
- Adopter projects reference the reusable `governance-lint.yml` cross-repo
  via a notation-scoped major tag (`@notation--v0`) rather than a dedicated
  repository's `@v1`. The tag name carries the version; the cosmetic
  difference is accepted.

## Plugin packaging and distribution §spec:plugin-packaging
*Status: complete*

The decomposition (§spec:governance-schema) ships as one Claude Code plugin
marketplace named `symphonize`, declaring four plugins — `notation`,
`compose`, `conduct`, `symphonize` — each rooted at `plugins/<name>/` and
listed in `.claude-plugin/marketplace.json` with
`source: "./plugins/<name>"`. Each plugin carries its own
`.claude-plugin/plugin.json`; skills resolve by convention from each
plugin's `skills/` directory. The marketplace and its umbrella plugin
share the name `symphonize` — the marketplace-named plugin is the
whole-product entry point.

### Observable behavior

- A user adds the marketplace once
  (`/plugin marketplace add repentsinner/symphonize`) and installs any
  subset. The recommended default is `symphonize`, which declares
  `dependencies` on compose and conduct and so pulls the whole product —
  notation included transitively. Installing `compose` or `conduct` alone
  auto-installs `notation`, which both declare as a `dependencies` entry;
  installing `notation` alone yields just the schema. Tastemaking without
  execution is `compose`; the reverse is `conduct`; everything is
  `symphonize`. §req:modular-adoption
- Commands appear under their plugin namespace: `/notation:init`,
  `/notation:lint`; `/compose:discover|plan|roadmap|triage`;
  `/conduct:next|orchestrate|clean`; `/symphonize:yolo`,
  `/symphonize:feedback`. The former monolithic `/symphonize:*` namespace is
  retired — its commands redistribute across the four plugins, and only
  `yolo` and `feedback` keep the `symphonize` prefix (now scoped to the
  umbrella plugin). Pre-1.0, the rename ships without aliases.
- The four plugins share one coordinated version line. A release bumps all
  four `plugin.json` versions together and publishes one
  `{plugin}--v{version}` git tag per plugin (`notation--v0.2.0`,
  `compose--v0.2.0`, `conduct--v0.2.0`, `symphonize--v0.2.0`). compose and
  conduct pin `notation`, and symphonize pins compose and conduct, at that
  shared version through their `dependencies` ranges.

### Dual packaging of notation

notation reaches adopters through two channels on one version line:

- The **plugin** (`plugins/notation/`) ships the `init` scaffolder and the
  workflow templates it copies into adopter repos.
- The **reusable workflow** `governance-lint.yml` stays at the repository
  root `.github/workflows/` — GitHub Actions resolves reusable workflows
  only from that path, and the repo's own CI calls it there. Adopters
  reference it cross-repo via
  `uses: repentsinner/symphonize/.github/workflows/governance-lint.yml@<major>`.

The git ref a workflow caller pins and the plugin version a `dependencies`
range resolves both originate from the same version line, so the scaffolder
always writes a workflow ref that exists and matches.

### Cross-plugin fragment assembly

Installed plugins are copied into `~/.claude/plugins/cache/` and cannot
read files outside their own directory — `../` into a sibling plugin fails.
So the residual that several commands duplicate verbatim — the
governance-root resolution algorithm and the architecture baseline
(§spec:architecture-baseline) — lives once under `fragments/` and is
assembled into each consuming skill file by a build step, with CI failing
on any drift from a fresh assembly. Each cached plugin stays self-contained
while the fragment keeps one source of truth. (The `§`-slug grammar is
command-specific guidance, not one verbatim block, so it is not a fragment.)
The marker and build mechanics live in `fragments/README.md`.

**Why a build step, not symlinks:** a symlink into a sibling plugin
resolves at install-time copy and dangles in the cache. Assembly resolves
at commit time, leaving each cached plugin self-contained, and the drift
check prevents the divergence a manual copy would invite.

### Rejected alternatives

- **Symlinked shared files** — fragile at cache-copy time (above).
- **Independent version numbers per plugin** — the plugins co-evolve in one
  repo behind hard dependency edges, so divergent versions inflate one
  plugin's number on another's change with no adoption benefit. Independent
  *installation* needs no version divergence.
- **`yolo` and `feedback` folded into conduct (or compose)** — rejected:
  `yolo` spans compose and conduct, so housing it in either couples the two
  sibling peers; the umbrella plugin depends on both without coupling them.
  §spec:governance-schema

### Tradeoffs accepted

- The `/symphonize:*` → `/{plugin}:*` rename breaks existing invocations.
  Accepted pre-1.0 (no compatibility contract); aliases would entrench the
  monolithic namespace the decomposition exists to retire.
- `feedback` has no functional dependency on compose or conduct, yet lives
  in the umbrella, so installing `notation`/`compose`/`conduct` alone omits
  it. Accepted: the recommended install is `symphonize`, which carries it,
  and a leftover meta command does not justify a fifth plugin. Revisit if
  adopters of a single layer ask for `feedback`.

## Notation contract §spec:notation-contract
*Status: complete*

notation defines what a well-formed governance document *is*: the
governance file formats, the `§req:`/`§spec:`/`§road:` slug rules, the
status-line format and placement, the cross-reference rules, and the
governance-root definition. The contract is content-agnostic — it governs
document *structure*, not authoring methodology (compose's) or development
process (conduct's). §spec:heading-addressing defines the slug coverage and
placement rules this contract enforces.

### Expressed, not distributed

The contract ships no document to adopters. Its executable form is the
reusable `governance-lint.yml` workflow — what the linter checks *is* the
contract — and its human-readable form is notation's own documentation.
compose and conduct are built against the same grammar and carry inline
what they need to produce conforming documents (§spec:plugin-packaging);
neither they nor the linter read a per-adopter conventions file. A
materialized `CONVENTIONS.md` in each adopter repo would be a second source
of truth to keep in sync with the linter — the drift this design exists to
prevent.

### Observable behavior

- governance-lint enforces, on every invocation with no opt-in switches:
  markdownlint over the governance documents; a valid status line on every
  `##` SPEC heading; the slug grammar of §spec:heading-addressing (a
  `§`-slug suffix on every `##` heading, unique within its prefix, every
  `§`-reference resolving to exactly one definition, positional addressing
  rejected); code spans and fenced blocks exempt from reference resolution.
  Vale runs when a `.vale.ini` exists, else is a silent no-op. CHANGELOG.md
  is excluded
  entirely (markdownlint and the structural checks both skip it):
  release-please generates it, so enforcing its shape fights the generator.
- These checks already run in symphonize's `governance-lint.yml`, which
  notation now owns; the decomposition re-homes them rather than rebuilding
  them.

### Version coherence

A consumer pins the contract two ways, both off notation's one version
line: the workflow by git ref (`@<major>`), the plugin by a `dependencies`
range. The floating major tag points at the release it names and does not
lag a renamed or restructured workflow. No separate version marker is
needed — the contract ships no file to carry one; ref plus dependency
already declare which schema version a repo targets.

**Why validate every `##` heading, not numbered sections only:** a
numbered-only status-line check matches zero sections in a slug-style
SPEC.md and reports success — a silent false green. This drift occurred
once (the workflow validated `## N.` sections while the grammar had moved
to slug headings; nothing caught it). Validating every heading removes that
failure mode. §req:modular-adoption

## YOLO mode §spec:yolo-mode
*Status: not started*

`/symphonize:yolo` runs the governance pipeline from a user-named entry
stage (`discover`, `plan`, `roadmap`, or `next`) through to a single pull
request that bundles the governance-document changes and the landed
implementation. It runs non-interactively: the agent makes the judgment
calls a person normally makes at each stage, records them, and surfaces
nothing for approval until the final PR. §req:priorities
§req:quality-attributes

YOLO mode is the `symphonize` umbrella plugin's command — the unattended
execution model of §spec:orchestration-loop extended *up* the pipeline.
`yolo` invokes commands across the layers it depends on (`/compose:plan`,
`/compose:roadmap`, `/conduct:next`), which is why it lives in the umbrella
that declares `dependencies` on both compose and conduct rather than in
either peer; the cross-plugin invocations resolve because installing
`symphonize` installs both. Where `/conduct:orchestrate` loops
`/conduct:next` inside an already-merged roadmap, YOLO also authors the
upstream governance documents the run needs and bundles everything onto one
branch. §spec:governance-schema

### Gates collapse, they do not disappear

The default pipeline has two kinds of gate: **human** gates between stages
(a person reviews REQUIREMENTS before `/plan`, SPEC before `/roadmap`, the
PR before merge) and **mechanical** gates inside `/next` (`/simplify`,
`/security-review`, CI, governance-lint). YOLO removes the human gates and
keeps the mechanical ones. The four human review points collapse into one:
a single review of the complete vertical slice — REQUIREMENTS → SPEC →
ROADMAP → code — in one PR, where the run creates and validates the
`§`-slug traceability chain in a single diff. §spec:pre-pr-review-gates
§spec:simplify-gate

### Observable behavior

- **Entry stage.** A required argument names the stage the run starts at;
  YOLO runs that stage and every downstream stage, and assumes the
  upstream stages already hold. When an entry stage would skip an upstream
  document a downstream one cites — a SPEC section references a `§req:`
  slug that `/plan`-entry would not otherwise create — YOLO backfills the
  minimal upstream entry so cross-references resolve, applying the same
  backpressure the individual commands use for thin upstream documents.
  §spec:requirements-discovery
- **Single branch, single PR.** Every stage commits to one branch; the PR
  opens once, at the end. No stage merges before the next begins, so the
  run carries no inter-stage merge dependency.
- **One commit per layer.** The bundle keeps separate conventional
  commits — `docs(requirements):`, `docs(spec):`, `docs(roadmap):`, and
  the implementation's `feat`/`fix`/etc. — so release-please reads the
  history correctly. The PR is one slice; the commits stay one per change.
- **One slice per run.** A run targets a single batch-sized vertical slice
  per §spec:vertical-first-batch-selection. Inputs larger than one batch
  route to the gated pipeline or `/conduct:orchestrate`.
- **Non-interactive curation.** `discover`, `plan`, and `roadmap` run
  without user input; the agent makes conservative choices and documents
  them in the commit, as sub-agents do under `--unattended`.
  §spec:unattended-flag-passthrough
- **Terminal state, risk-tiered.** Once the mechanical gates pass, the
  bundle's merge eligibility follows its conventional-commit risk class:
  - A breaking change (`!` or a `BREAKING CHANGE` footer) always stops at
    a mergeable PR for human review.
  - Clearly low-risk classes (`docs`, `chore`, `refactor`, `style`,
    `test`, `ci`, `build`) auto-merge.
  - `feat`, `fix`, and any class the run cannot confidently classify stop
    for review. The mapping is configurable; the default is conservative.
  - `--yolo-hard` auto-merges every class once the mechanical gates pass,
    for trusted or scheduled contexts.

  With no flag, a run stops at a mergeable PR — that PR is the one retained
  human gate. §req:constraints
- **Failure is explicit.** A run that cannot reach all-gates-green — CI
  red after its attempts, a blocking `/security-review` finding, or an
  agent unable to proceed — leaves a draft PR with diagnostics and stops.
  It never leaves a broken branch or a partially merged state.

**Why YOLO suits only bounded, low-risk slices:** the gated pipeline's
value is cheap early correction — a person kills a bad requirement or
design before any code exists. YOLO writes code against un-reviewed
design, so a design the reviewer rejects at the final PR wastes the
implementation built against it. YOLO pays off when the agent's design is
likely correct — small, familiar work — and wastes effort when the design
needs human steering. It is an opt-in mode, not the default path; the
gated, human-reviewed pipeline remains the norm. §req:constraints

**Why risk-tiered auto-merge keys on the commit type:** conventional-commit
type already encodes semver impact, which tracks change risk — a breaking
change is the most expensive to land wrong, a docs or chore change the
least. Gating auto-merge on that classification reuses a signal the
project already produces instead of inventing a separate risk model. The
classifier trusts the agent's own commit type, so the conservative default
— review anything not clearly low-risk — keeps a mis-typed change from
merging unattended.

**Rejected alternatives:**

- **Auto-merge every class by default.** Rejected: it overrides the
  never-merge-directly posture for every change, including breaking ones.
  `--yolo-hard` offers this as an explicit opt-in instead. §req:constraints
- **A separate PR per stage, auto-merged in sequence.** Rejected:
  inter-stage merges reintroduce the gating and merge-conflict friction
  YOLO exists to remove, and split one slice's traceability across four
  PRs. One bundled PR reviews the whole slice at once.
- **Skip the mechanical gates for speed.** Rejected: non-interactive
  execution makes the mechanical gates the only in-run safety net.
  Dropping them trades a bounded time saving for unbounded risk.

**Tradeoffs accepted:**

- A rejected design wastes the implementation built against it — bounded
  by scoping YOLO to low-risk slices.
- The risk classifier is only as honest as the commit type it reads; the
  conservative default mitigates but does not remove this.
- Non-interactive end-to-end execution widens the blast radius of a
  prompt-injected input, a destructive action, or a flawed design — no
  person inspects the run until the final PR. The one-shot input is
  untrusted attack surface; the mechanical gates and the execution sandbox
  are the only in-run protection. §req:quality-attributes

## Repo-state reconciliation hook §spec:repo-state-reconciliation
*Status: complete*

An agent works from a snapshot of repo state taken when it last looked,
and assumes it is the only actor. A human merges the open PR, force-pushes
the branch, or advances `origin/main` while the conversation continues —
and the agent keeps asserting the merged PR is open, pushes commits onto a
branch that no longer exists upstream, or builds on a stale base. The
governance loop's premise is that the docs and PRs reflect actual state
(§req:success-criteria); an agent reasoning from stale state corrupts that
premise from inside.

Symphonize ships a Claude Code `UserPromptSubmit` hook in the conduct plugin
(`plugins/conduct/hooks/hooks.json` registering
`plugins/conduct/hooks/reconcile-repo-state.sh` via
`${CLAUDE_PLUGIN_ROOT}`) that reconciles the agent's view of repo state with
the remote before each turn, and surfaces any divergence as conversation
context via `hookSpecificOutput.additionalContext`.

### Observable behavior

- Before each user turn, the hook performs a **read-only** reconcile: a
  rate-limited `git fetch --prune`, then a comparison of the current branch
  against its upstream and the integration trunk (the repository's resolved
  default branch, §spec:integration-ref), and of the branch's pull request
  against its remote state.
- The hook injects context **only when reality diverges** from the naive
  "nothing changed since I last looked" assumption — the current branch's
  PR is merged or closed; the branch is behind the resolved trunk; the
  branch no longer exists on the remote. When nothing diverges, it injects
  nothing.
- The divergence is reported as a specific contradiction at the point of use
  (e.g. "PR #118 for this branch is MERGED"), not a status dump.
- The hook never blocks the prompt and never mutates the working tree or the
  remote (no checkout, pull, rebase, push). It reports; the agent and user
  decide.
- The hook degrades to a silent no-op outside a git repository, in detached
  HEAD, when `gh` is unavailable or unauthenticated, or when the network is
  unreachable. Absence of remote state is never reported as divergence.
- The fetch is rate-limited via a per-repo stamp file: the hook skips the
  network round-trip when one ran within a short window (default 300s), so
  most turns add no latency. PR state is at most one window stale.

### Why a hook, not an instruction

No hook fires on the agent's generated text, so nothing can inspect a
stale assertion after the agent makes it and force a correction. The only
available lever is to put fresh ground truth into context *before* the
turn, where it contradicts the stale assumption at the moment the agent
would act on it. This is a floor raise, not behavior policing: it cannot
guarantee the agent heeds the correction, but it removes the excuse of not
knowing.

The mechanism is chosen over a passive instruction — a CLAUDE.md note or a
remembered preference — because passive reminders compete for attention
against everything else in context and get normalized away within a
session. A reminder the agent is free to skip is the failure mode this
section exists to remove; injected ground truth at the decision point is
not skippable in the same way.

### Why shipped in the plugin

The hook lives in the conduct plugin bundle (`plugins/conduct/hooks/hooks.json`
plus a script referenced via `${CLAUDE_PLUGIN_ROOT}`), not in a user's
`settings.json`. Settings hooks bind to one machine and do not travel;
a plugin-shipped hook installs with the plugin and every adopter inherits
it. Keeping agents honest about external state is dispatch-layer
infrastructure — it belongs with conduct's execution machinery that assumes a
current view of the repo. §req:modular-adoption

### Rejected alternatives

- **`SessionStart` hook.** Rejected: it snapshots once and rots. The
  failure being fixed is mid-session drift — a PR merged while the
  conversation is open — which a start-of-session check never sees.
- **A blocking or auto-correcting hook** (deny the prompt, auto-rebase,
  auto-fetch-and-pull). Rejected: a reconciler that mutates the tree or
  blocks work on stale state can clobber in-progress work and surprises
  the user. Reconciliation reports; it does not act.
- **A passive memory or CLAUDE.md instruction.** Rejected: this is the
  status quo the section replaces. It relies on recall and loses to
  attention competition.
- **A flat repo-status dump every turn.** Rejected: undifferentiated
  status gets skimmed and adds noise on every turn. Reporting only the
  contradiction keeps signal high and output silent when state is clean.

### Tradeoffs accepted

- Bounded staleness: the rate-limited fetch trades a few minutes of
  possible PR-state lag for the elimination of a per-turn network tax.
  §req:quality-attributes
- PR-state detection depends on `gh`; without it the hook still reports
  branch ahead/behind from local refs, but not merge state. Degraded, not
  broken.
- The response remains model-judged. Injecting the contradiction raises
  the floor but does not force the agent to act on it. Acceptable — the
  alternative (no fresh state at all) is strictly worse.

## Reconcile hook names the real base §spec:reconcile-hook-true-base
*Status: not started*

The reconcile hook (§spec:repo-state-reconciliation) compares a branch
with the resolved trunk and calls the result "its base", even when the
branch's PR targets another branch. On a stacked PR the message is wrong
on every turn, and an agent that trusts the word "base" merges the trunk
into a branch based elsewhere. Reported in #231.

- When the branch has an open PR, the hook compares the branch with the
  PR's base branch and names it as the base.
- When the branch has no PR, the hook compares it with the resolved
  trunk and calls it "the default branch", without claiming it is the
  branch's base.
- A PR from a fork compares with the PR's base on the upstream
  repository, not with the fork's default branch.

*Why*: the hook's message is phrased as an instruction and repeats every
turn, so a wrong base produces a wrong action, not only a wrong report.

## Heading addressing §spec:heading-addressing
*Status: complete*

A governance document addresses its units by slug. Today only top-level
sections carry slugs — `##` in SPEC/REQUIREMENTS, `###` in ROADMAP — so a
subsection has no address: a reference to a subtopic collapses to its parent
section and loses precision, and a spec organized as chapters with topical
subsections cannot be cross-referenced at the grain its own work happens.
§req:large-spec-addressing

This section defines the addressing grammar. It supersedes the slug-coverage
and placement rules stated in §spec:notation-contract and the `### §road:slug`
heading format retained by §spec:thin-roadmap-workstreams. The cross-reference
resolution, status-line, and CHANGELOG rules of §spec:notation-contract are
unchanged.

### Observable behavior

- **A slug on every section, optional below it.** Every `##` heading in
  SPEC.md, REQUIREMENTS.md, and ROADMAP.md carries a `§<prefix>:slug` — `§spec:`,
  `§req:`, `§road:` respectively. A heading deeper than `##` may carry one; it is
  required only to make that heading referenceable. The `#` document title is
  exempt — the filename addresses it. §req:low-friction-governance
- **Suffix placement, uniform across the three documents.** A slug sits at the
  end of its heading text: `### Tool change workflow §road:tool-change`. ROADMAP
  no longer writes the slug first with no title.
- **Flat, unique namespace.** A slug encodes no hierarchy — `§spec:tool-change`,
  never `§spec:machine-control/tool-change`. Each slug is unique within its
  prefix across the governance root; a duplicate definition fails
  governance-lint. Markdown depth is presentation, the slug is identity, so an
  address survives promotion, demotion, and reordering untouched.
- **Every reference resolves to exactly one heading.** A `§`-reference that
  matches no defined slug, or more than one, fails governance-lint. Code spans
  and fenced blocks are exempt, as today. One resolver subsumes the uniqueness
  and dangling-reference checks.
- **Positional addressing is rejected.** A heading whose text begins with a
  numeric ordinal (`## 8. Machine control`) fails governance-lint; a topic name
  that merely starts with a digit (`## 3D visualization`) passes. A `§`-reference
  to a numeric address (`§8.9`) fails at the same gate, code spans and fenced
  blocks exempt. A heading numbered in prose (`### Stage 1 — envelope check`)
  draws a Vale warning, not a failure: the number may describe the system
  (`Stage 2 bootloader`) rather than the document's structure, so a human
  accepts or renames it.
- **Status lines stay orthogonal.** A valid status line is still required on
  every `##` SPEC heading and nowhere else; slugs and status lines compose
  without interacting. §spec:notation-contract

| Document | Slug prefix | Slug required on | Status line |
|----------|-------------|------------------|-------------|
| REQUIREMENTS.md | `§req:` | every `##`; deeper optional | none |
| SPEC.md | `§spec:` | every `##`; deeper optional | every `##` |
| ROADMAP.md | `§road:` | every `##`; deeper optional | none |

### Why explicit slugs, not slugs inferred from heading text

An inferred slug — `slugify(heading text)` — would drop the slug from the
heading and read it from the title instead. It is rejected because a slug is a
stable identity and a title is presentation this project edits routinely (prose
passes, compression). Deriving identity from the title recouples the two, so a
heading copyedit churns every reference that cited it — the renumbering disease
transposed from numbers to words. Repeated subsection titles ("Observable
behavior", "Rejected alternatives") would also collide, forcing positional
disambiguation, the fragility this grammar exists to remove. An explicit slug is
decoupled from its title: a heading reworded for prose keeps its address.
§req:quality-attributes

### Why optional below the section level

Requiring a slug on every heading at every depth would tax every document
forever — symphonize's own spec would slug dozens of "Observable behavior" and
"Rejected alternatives" subsections that nothing cites, against
§req:low-friction-governance. Optional deeper slugs make precision available and
cheap rather than mandatory: an author slugs a subsection when, and only when,
something references it. A large adopter slugs the subtopics its roadmap cites
and leaves the rest bare; a small project slugs almost nothing below its
sections. The resolver guarantees that whatever is cited is addressable and
resolves. §req:large-spec-addressing

### Why retire positional addressing

A number keyed to a section's position breaks the moment a section is inserted,
removed, or reordered, and tooling keyed to the old positions then matches
nothing and reports success — the silent false green §spec:notation-contract
guards against. Rejecting numbered headings and numeric references at the lint
gate, alongside the slug grammar, closes that failure mode for an adopter
migrating off a numbered scheme. §req:large-spec-addressing §req:modular-adoption

### Adopter migration

Retiring ordinals breaks anything keyed to section numbers outside the
governance files — `@spec §8.9` test annotations, coverage tooling that greps
them against `## N.` headings. Left unconverted, such tooling matches zero
sections and reports success. An adopter's migration converts heading numbers to
slugs and the external annotations and tooling that referenced them in the same
change. notation's adopter documentation and the `init` scaffolder own this
guidance; symphonize's own documents already use slug headings, so its migration
is the placement and coverage change only. §req:modular-adoption

### Rejected alternatives

- **Mandatory slug on every heading at every depth.** Uniform and maximally
  addressable, but it taxes every document with slugs on uncited boilerplate and
  forces unique names on repeated subsection titles. Rejected against
  §req:low-friction-governance — optional deeper slugs give the same
  addressability where it is used.
- **Slugs inferred from heading text** (see above). Rejected: recouples identity
  to presentation and collides on repeated titles.
- **Inferred slugs matching a Git host's anchor algorithm** (e.g. GitHub's).
  Rejected: it would weld a host-agnostic contract to one host's mutable,
  position-deduped rule, and the apparent benefit — references that double as
  clickable anchors — does not exist while references are plain text rather than
  markdown links.
- **Hierarchical slugs** (`§spec:machine-control/tool-change`). Rejected:
  encoding containment in the identifier reimports the renumbering disease —
  promoting a subsection to a section breaks every reference. Flat slugs survive
  restructuring.

### Tradeoffs accepted

- Optional deeper slugs let an author cite a parent section when the precise
  subsection is unslugged, losing precision. This is a discipline matter, not a
  correctness one; the authoring commands encourage slugging the unit cited.
- An explicit slug duplicates words from its heading when the author picks a slug
  that echoes the title. The duplication is benign — the slug is the stable
  identifier, deliberately allowed to differ — and avoidable with a short slug.

## Integration-ref resolution §spec:integration-ref
*Status: complete*

symphonize's commands and the batch-agent protocol hardcode `main` as the
integration branch: `git checkout -b … origin/main`, "verify main is current",
`git log main..<branch>`, reading ROADMAP.md from `origin/main`, rebasing onto
`origin/main`. A project whose trunk is `develop` — or anything other than
`main` — targets the wrong branch in every command (§req:modular-adoption).
Reported by an external adopter whose trunk is not `main`.

### Observable behavior

- **The integration trunk is resolved once, not hardcoded.** Commands and
  protocols reference a single resolved trunk branch rather than the literal
  `main`, defaulting to the repository's own default branch so a non-`main` trunk
  works without per-command edits. The `main`-relative comparisons in
  §spec:clean-supersession-safety and §spec:repo-state-reconciliation use the
  resolved trunk.

### Why resolve rather than hardcode

The contract serves adopters beyond symphonize's own repository
(§req:modular-adoption), and those adopters do not all use `main`. Resolving the
trunk from the repository's default branch — rather than introducing a
configuration file — keeps the "no state beyond governance documents" constraint
intact while removing the wrong-branch failure for every non-`main` project.

The single trunk is a deliberate scope boundary, not just an implementation
choice: symphonize is trunk-based / GitHub Flow only and does not model
GitFlow/GitLab-Flow long-lived branches or the merge-forward cascade
(§req:constraints).

### Scope

The hardcoded trunk spans conduct (`next.md`, `review.md`, `clean.md`,
`protocols/batch-agent.md`) and compose (`triage.md`, `roadmap.md`), plus the
`main`-relative descriptions in §spec:clean-supersession-safety and
§spec:repo-state-reconciliation. The change is cross-plugin and touches the
shared branching convention every agent inherits.

## Batch delivery §spec:batch-delivery
*Status: complete*

Every attempted batch ends landed or in an explicit failure, never a silent
no-op. A ROADMAP batch lands on its section branch, recorded in the section PR;
a spec target or repair batch lands in its own reviewable PR
(§spec:section-delivery). A partial success that reads as completion is the worst failure
mode — the loop advances believing a PR exists, the ROADMAP keeps listing shipped
work, and the gap surfaces only on a later manual check. Delivery is therefore a
hard completion gate, owned by the dispatch layer. §req:success-criteria

The original defect: a batch agent ran its mandatory quality gates as Skills and
stalled, because a Skill ends a sub-agent's turn before delivery — it committed
its work, emitted the review, and stopped (observed twice, #132). The gates now
run at the dispatch layer, where the session loop survives a Skill
(§spec:batch-agent-leaf), so the stall cannot recur. The dispatch layer's
former *recovery* path — adopt the committed worktree and finish delivery — is
now the *primary* delivery path, exercised every batch.

### Observable behavior

- **Delivery is a hard completion gate.** `/conduct:next` does not report success
  until the batch has landed: for a ROADMAP batch, the section branch has advanced
  to the batch's head and the section PR records the batch; for a spec target or
  repair batch, a reviewed PR exists. Anything short of that is a failure, not a
  partial success. Removing the shipped workstream from ROADMAP.md is part of the
  same gate.
- **The dispatch layer delivers.** The batch agent returns a pushed branch; the
  dispatch layer runs the review gates against it, re-runs CI, removes the shipped
  ROADMAP workstream, and lands the batch. When the agent instead returns a failure
  (no pushed branch), the dispatch layer adopts the worktree's committed work and
  delivers from it — the commits are the source of truth.
- **Delivered branches use the conventional name.** A batch branch follows
  `<type>/<scope>-<slug>` and a section branch `<type>/<section-slug>`, never the
  `worktree-agent-<id>` name the isolation harness assigns to the worktree.
- **Delivered types are derived.** A batch branch and a PR title take the
  highest-impact type among the commits they carry, in the one order
  `/conduct:next` defines, and a section branch takes its first batch's type.
  A fix-only batch delivers a `fix/` branch and a `fix:` title, so the squash
  subject cuts a patch release (§spec:release-automation-options).

### Why recovery from commits, not resume

In-band resumption of a stalled sub-agent is not assumable. `SendMessage`-based
resume is gated behind Claude Code's `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS`,
which is off by default and — because the gate is read at module init — takes
effect only through a shell-level environment export before launch, not through
`settings.json`. It is also version-dependent. So when an agent fails to push, the
dispatch layer finishes delivery from the worktree's commits, which already exist,
without depending on any resume mechanism.

Reported by the maintainer (#132) and corroborated by two stalls observed in
practice.

## Batch isolation §spec:batch-isolation
*Status: complete*

A batch agent dispatched with worktree isolation has run in the user's
main checkout and in another agent's worktree. There its first git
command, a hard reset, destroyed uncommitted files and moved the local
trunk ref. Concurrent loops in one clone then amended each other's
commits, because worktrees share one object store and one branch
namespace. The same dispatch also produces two kinds of worktree name,
one of them an opaque `agent-<hash>`, and `/conduct:review` leaves the
delivered PR in that directory. Reported in #192, #188 and #187.

- The batch agent confirms its isolation from git before any git
  command: its branch is neither the trunk nor another batch's branch,
  and `git worktree list` shows its path as its own linked worktree.
- When isolation fails, the batch agent stops and reports it. It runs no
  reset, amend, or branch change in a tree it does not own.
- No destructive git command runs before isolation is confirmed, and none
  discards uncommitted changes.
- Every worktree a dispatch creates has a readable name derived from its
  branch.
- `/conduct:review` checks a delivered PR out into a readable worktree and
  names its path, so the user tests it without searching.
- `/conduct:next` refuses to start while another loop runs in the same
  clone, and points to separate clones for parallel loops.

*Why*: the harness's isolation flag states an intent; git state is the
evidence. A batch that cannot prove where it is runs commands that can
destroy work the user never committed.

## Codex support §spec:codex-support
*Status: in progress*

Codex users cannot install or run Symphonize's Claude Code commands today.
The commands depend on Claude plugin paths, hooks, worktrees, subagents, and
`/goal`. A Codex user needs the same governance pipeline where Codex can
perform it, with clear limits where it cannot. This section addresses #218
and the modular adoption goal (§req:modular-adoption).

### Observable behavior

- A Codex user can install a documented Symphonize package and invoke the
  applicable notation, compose, conduct, and symphonize workflows as Codex
  skills. The documentation maps each Claude command to its Codex skill and
  lists prerequisites and unsupported behavior.
- Both packages produce and use the same governance file format, slug
  references, lint rules, and reusable GitHub workflow. A document created
  with either package works with the other. §req:success-criteria
- Each supported Codex workflow has the same user-visible deliverable and
  completion gate as its Claude counterpart. It uses Codex runtime paths and
  available worktree and subagent operations instead of Claude-specific
  variables or directories. If the runtime lacks a required operation, the
  workflow reports the limit before it changes the project.
- The Codex package documents whether repo-state reconciliation runs through
  a trusted local hook or an explicit workflow step. Unattended orchestration
  is offered only when Codex has a verified turn-resumption mechanism that
  preserves the PR delivery gate; otherwise the package directs users to run
  one batch at a time.
- Package checks validate the Codex manifest, skill references, generated
  files, and shared-content consistency. A smoke test exercises installation
  and the governance workflow in Codex.

### Packaging and shared content

The Codex package is a skills-based plugin rooted at this repository. The
Claude marketplace remains the Claude distribution channel
(§spec:plugin-packaging). Codex skills point to the existing skill files
where behavior is portable. Provider-specific behavior stays in small
adapters, so a governance rule does not need two independent edits. Package
checks catch adapter and manifest drift.

The Codex entry points keep the four capability groups, even if Codex's
plugin format cannot reproduce Claude's dependency graph or slash-command
names. The recommended install exposes all four groups. The docs state any
difference in partial installation. This preserves the purpose of modular
adoption without depending on Claude's manifest semantics.

### Why this design

Codex packages reusable instructions as skills, while the current Claude
package exposes commands. A separate package lets each runtime use its own
entry points without changing the governance contract. Shared workflow
content limits behavior drift. Package checks test path resolution
from an installed package, not only from this source tree.

Codex supports plugin hooks for local installs, but users approve their use.
The package cannot treat a hook as active until that trust is established.
Codex packaging guidance also excludes hooks from public directory
submissions. An explicit reconciliation step keeps the core workflow usable
when the hook is unavailable.

### Alternatives and tradeoffs

- Reusing the Claude plugin files unchanged was rejected because Claude
  command metadata, runtime paths, and `/goal` do not establish Codex
  behavior.
- Maintaining independent copies of every workflow was rejected because
  governance rules could diverge without a failing check.
- A new always-on runner was rejected. It adds persistent machinery beyond
  the file-based constraint (§req:constraints) and is not required for
  interactive planning and single-batch delivery.

The Codex package may expose different invocation names and may require an
explicit reconciliation step. The installation and command guide shows these
differences.

## Feedback files and does not fix §spec:feedback-files-only
*Status: not started*

Run inside a repository that holds the reported code, including
symphonize's own, `/symphonize:feedback` fixes the problem it was asked
to report. Reported in #64.

- `/symphonize:feedback` drafts and files an issue, and changes no file in
  the working tree.
- It states its role at the top of the command: it reports problems; it
  does not implement them.

*Why*: a fix made in a feedback session skips the issue, the review, and
the record that a problem existed.

## Intent and execution §spec:document-ownership
*Status: not started*

The governance documents mix what the product does with how far its
building has got. SPEC.md holds intent and a status line each builder
updates, and ROADMAP.md, which compose writes, is a plan sized to one
agent session. As agents plan and run longer work alone (`/goal` already
does much of what `/conduct:orchestrate` does), that execution layer
shrinks. Compose's documents must not depend on the builder that shrinks.
Conduct also edits documents compose owns, and reads roadmap rules that
exist only in compose's instructions. §req:hardened-seams

The documents divide into intent, practice and execution, each with one
writer, and notation's contract (§spec:notation-contract) defines them
all:

| Side | Files | Writer |
| --- | --- | --- |
| Intent | REQUIREMENTS.md; SPEC.md sections, their creation and their settling (§spec:spec-fidelity) | compose |
| Practice | PRACTICES.md | theory (§spec:theory) |
| Execution | ROADMAP.md; in-flight state such as `.symphonize-progress.local.md`; PRs | the builder (§spec:builder-contract) |

Observable behavior:

- SPEC.md states intent only. A section's state is computed:
  `complete` when the trunk holds a passing acceptance check that cites
  the section for each of its observable behaviors, `in progress` when an
  open PR cites it, and `not started` otherwise. `/notation:lint` reports
  each section's state.
- A project whose acceptance checks do not yet cite sections keeps the
  status line, and the builder writes it. governance-lint accepts either
  form, and reports each section still on a status line.
- ROADMAP.md is the builder's plan. The command that writes it moves
  from compose to conduct, as `/conduct:roadmap`. A builder that plans a
  section by itself writes no ROADMAP.md, as in direct spec delivery
  (§spec:direct-spec-delivery).
- Notation's contract defines the ROADMAP forms a builder reads (section,
  workstream, dependency, blocked, `**Verify:**`) and the section states.
  governance-lint checks the forms a document shows: each workstream
  cites a `§spec:` section, each ROADMAP section carries a `**Verify:**`
  block, and each dependency names a `§road:` workstream.
- Each plugin declares the files and fields it writes. CI fails when two
  plugins declare one, and the failure names both plugins and the field.
- `/compose:plan` settles each `complete` section it finds unsettled
  (§spec:spec-fidelity). No builder settles.

*Why* the line falls between intent and execution: a SPEC section's
observable behavior is what every builder consumes, whether conduct,
`/goal`, another runtime or a person. Everything on the far side of that
line can change with agent capability, and nothing on the near side has
to change with it.

*Why* the state is computed: a stored status line is a derived value
beside its source (§spec:architecture-baseline, principle 6), and every
builder would have to keep it true. The trunk and the open PRs already
hold the facts.

*Why* the roadmap moves to the builder: sizing work to one agent session
is an execution concern, and the first to fall away as agents improve.
Product judgement about slices lives in SPEC.md, as observable behavior
per section.

Rejected alternatives:

- **Progress in a separate file the builder writes.** Rejected: it
  stores again what the trunk and the PRs show.
- **Conduct keeps status transitions in SPEC.md.** Rejected: it ties
  compose's document to one builder's write rules.
- **The roadmap stays with compose.** Rejected: compose would carry an
  execution format that a capable builder discards.

Tradeoffs accepted:

- Computed state needs acceptance checks that cite sections. Projects
  without them keep a status line until they add them.
- `/compose:roadmap` users move to `/conduct:roadmap`, with no alias
  before 1.0.
- A completed section stays unsettled until `/compose:plan` next runs.

## Builder contract §spec:builder-contract
*Status: not started*

Conduct is one way to land SPEC sections, and as agents improve it is
the part most likely to shrink or go. Its mechanisms (worktrees, locks,
loops, dispatch) are what the platform absorbs. Its policies are not:
review gates before a PR, delivery a person can review in one sitting,
and stopping when the trunk is red. Unless those policies live outside
conduct, cutting conduct drops them. §req:hardened-seams
§req:review-at-human-scale

Notation's contract defines what any builder takes and returns:

- **Input:** one or more SPEC sections, and the project's
  `PRACTICES.md` when it exists.
- **Output:** a PR that cites each section it lands, carries evidence
  for each observable behavior, names the decisions left open, and passes
  `/theory:check`.
- **Policies:** the builder opens no PR while the trunk's CI is red,
  except to repair it (§spec:red-trunk-stops-the-line); a person reviews
  once per finished section (§spec:section-delivery); a change costly to
  undo reaches a person before it lands.

Observable behavior:

- Conduct implements the contract. A second implementation, a short
  skill that hands a SPEC section to the runtime's own goal loop, lands
  the same section with no change to compose or theory.
- The review gates move to theory: `/theory:check` runs the
  simplification, security and code-review checks a builder calls before
  opening a PR.
- A benchmark run (§spec:measured-value) can use either builder.

*Why* a contract, not a cut: the platform's loop improves on its own
schedule. With the policies in the contract and the gates in theory,
conduct can shrink to what the platform still lacks, one mechanism at a
time, and each cut shows in the benchmark.

Rejected alternatives:

- **Remove conduct now and rely on `/goal`.** Rejected: the gates and
  the delivery policies would go with it, and nothing would measure what
  was lost.

Tradeoffs accepted:

- The gates add a theory dependency to every builder.

## Theory plugin §spec:theory
*Status: not started*

The build-practice advice exists only as fragments pasted into compose
and conduct (§spec:plugin-packaging), and its project record is a
section inside SPEC.md that `/compose:plan` writes. A project that runs
none of the pipeline cannot adopt it, and SPEC.md gains a second
writer. §req:hardened-seams §req:modular-adoption

Theory is a fifth plugin in the marketplace (§spec:governance-schema).
It owns the architecture baseline (§spec:architecture-baseline), the
quality baseline (§spec:quality-baseline), the development principles
(§spec:development-principles), and the debt ledger they produce
(§spec:debt-paydown). It depends on no other plugin.

Observable behavior:

- `/theory:baseline` carries the principles, each with its test and
  default mechanism. Its description makes Claude load it when code is
  written or reviewed, and it directs the agent to the project's record.
- `/theory:record` agrees each principle's mechanism with the user, and
  writes `PRACTICES.md` at the repository root: the mechanism and
  enforcement of each principle, or "not applicable" with the reason, or
  an accepted shortfall with its consequence and the user's agreement;
  each checker, its CI step and its baseline path; and the recorded gaps,
  each with its location and consequence, and marked when an attacker can
  reach it. It adds one line to the project's agent instructions file
  (`CLAUDE.md` or `AGENTS.md`) that names `PRACTICES.md` and
  `/theory:baseline`.
- `/theory:audit` finds baseline failures, security findings and
  extraction candidates (§spec:package-extraction), updates the gaps in
  `PRACTICES.md`, and reports the count of baseline entries and gaps
  against the previous run.
- `/theory:check` judges a diff against `PRACTICES.md` and reports each
  failed test with the principle, file and line.
- An adopter who installs theory alone runs `/theory:record`, then
  `/theory:check` before each PR and `/theory:audit` from time to time.
  No SPEC.md, ROADMAP.md or other plugin is needed.
- In the pipeline, `/compose:plan` calls `/theory:record` when
  `PRACTICES.md` is absent and `/theory:audit` on each run.
  `/conduct:roadmap` reads the gaps to place preparatory workstreams
  (§spec:preparatory-refactoring). The batch agent loads
  `/theory:baseline`, and the gates in `/conduct:next` call
  `/theory:check`. Compose and conduct read `PRACTICES.md`, never write
  it, and carry none of theory's principle text.
- Where another section names the adopter's `§spec:architecture` record,
  the record is `PRACTICES.md`, and where it names `/compose:plan` writing
  that record, `/theory:record` or `/theory:audit` writes it.

*Why* a file of its own and not a SPEC.md section: a standalone adopter
would otherwise carry compose's document and notation's grammar to hold
theory's data, and SPEC.md would have two writers
(§spec:document-ownership).

*Why* `PRACTICES.md`: the file records how the project builds and what
it owes, not the design of what it builds.

*Why* the agent instructions line: an agent reads its instructions file
on every session and finds no other file unprompted. Enforcement does
not rest on the agent reading it. The checkers run in CI and
`/theory:check` gates each PR.

*Why* a skill call and not pasted text: a skill invoked by its
`plugin:skill` name loads that skill's text into the conversation, and a
plugin's `dependencies` installs theory with compose or conduct. The
text then has one copy, versioned with theory.

Rejected alternatives:

- **The record in SPEC.md's `§spec:architecture`.** Rejected for the
  reasons above.
- **Theory inside the umbrella plugin.** Rejected: installing the
  umbrella installs everything, so theory could not stand alone.
- **Build-time copies sourced from theory.** Rejected: the copies stay,
  and a standalone adopter still gets nothing.
- **Compose and conduct read the record only.** Rejected: the batch
  agent would lose the principles that have no per-project choice.

Tradeoffs accepted:

- Installing compose or conduct also installs theory.
- An adopter's `§spec:architecture` section moves to `PRACTICES.md`, with
  no migration path before 1.0.
- The batch agent calls `/theory:baseline` itself. The docs do not
  confirm that a subagent's `skills:` preload accepts a plugin-namespaced
  name, so the protocol does not rely on it.

## Checked seams between plugins §spec:checked-seams
*Status: not started*

Compose and conduct name each other's commands in about fifteen places,
so a plugin installed alone points its user at commands they lack.
Nothing fails when one plugin's text starts to rely on another's
internals. §req:hardened-seams

Observable behavior:

- A plugin's skills, protocols, hooks and scripts name another plugin's
  commands, files or paths only when the plugin declares it in
  `dependencies`. CI fails a PR that adds any other reference, and the
  failure names the plugin, the file, and the plugin it reached.
- The umbrella plugin depends on every plugin and holds the pipeline:
  which command follows which, and what each hands to the next.
- Compose and conduct report outcomes as document state, such as "this
  section fits one PR" or "this section has no workstream that reaches
  the surface", and do not name the other's commands.
- Notation holds example governance documents covering every form its
  contract defines. CI lints them, and lints each governance-file example
  a skill shows, so a format change that breaks a consumer's example
  fails the PR.
- Theory holds an example `PRACTICES.md`, and CI checks it against
  theory's own format.
- Text shared by several plugins is assembled only from a plugin they
  all declare as a dependency, such as notation's governance-root
  resolution.

*Why* the dependency list is the boundary: it already decides what an
install brings, so a reference outside it is a reference to something
the adopter may lack.

*Why* examples as the contract test: compose's and conduct's
instructions are prose, and the documents they write and read are what
can be checked. An example that stops passing shows the drift before a
live run does.

Rejected alternatives:

- **Review alone holds the seams.** Rejected: the cross-references
  accumulated under review. §req:hardened-seams
- **Name the other plugin's command when it is installed.** Rejected: the
  text still depends on the sibling's command names.

Tradeoffs accepted:

- A user of compose or conduct alone sees the next step as document
  state, not a command name. The umbrella names the command.

## Generated runtime packages §spec:generated-runtime-packages
*Status: not started*

The Codex copies of `/conduct:next` and the batch agent protocol are
kept by hand under `codex-src/`, and they drifted from their sources
twice in one week. §req:hardened-seams §spec:codex-support

Observable behavior:

- Each runtime package is generated from the Claude plugin source. No
  runtime-specific copy of a skill or protocol is kept by hand.
- A step that differs by runtime is marked in the source and scoped to
  its runtime. The generator emits the step for that runtime only.
- CI regenerates every runtime package and fails on any difference, and
  on any generated file with no source.

*Why* one source with scoped steps: a fix to the shared behavior lands
once. A runtime difference is visible beside the behavior it changes,
where a reviewer of either sees both.

Rejected alternatives:

- **A drift check between hand copies and sources.** Rejected: the check finds the drift; one
  source removes it.

Tradeoffs accepted:

- The Claude sources carry runtime markers for the steps that differ.

## Measured value §spec:measured-value
*Status: not started*

Nothing shows whether compose, theory or conduct makes an agent's work
better than the agent alone, or by how much. Agent capability changes
with each model release, so a part that paid for itself last quarter may
cost more than it returns now, and only a measurement says when to cut
it. §req:measured-value

The test suite has four layers, each answering one question at its own
cost:

| Layer | Question | Runs | Grader |
| --- | --- | --- | --- |
| Contract tests | Is each part well-formed, and does each seam hold? | Every PR | governance-lint, the shell suites, the example documents, the seam checks (§spec:checked-seams) |
| Command evals | Does each command do its job? | Each release, and each PR that changes the command | Checks against fixture repositories |
| Ablation benchmark | Does each part make the result better? | Each release | A hidden acceptance suite per fixture |
| Model reruns | Does it still? | Each new model | The ablation benchmark's graders |

Observable behavior:

- Command evals run each command against a fixture repository and grade
  the result. Examples: `/theory:check` and `/theory:audit` against
  repositories with seeded defects, scored on defects found and false
  reports; `/compose:discover` against a brief with a buried requirement,
  scored on whether it surfaces it; `/compose:plan` output, scored on
  observable behavior and a *Why* per section.
- The ablation benchmark gives one brief and one model to each
  configuration: a bare agent with its runtime's goal loop; plus compose;
  plus compose and theory; and the full pipeline. Each configuration
  then receives two follow-up change requests to the same codebase.
- Each run reports acceptance checks passed, regressions on the
  follow-ups, tokens, wall time, the times a person was asked to decide,
  and the PRs a person had to read. Each configuration runs five times or
  more, and the report shows the spread.
- The fixtures cover a greenfield brief, a brownfield repository with
  known debt, an ambiguous request that hides a requirement, and a task
  that invites a security flaw. Each fixture's acceptance suite is
  written before any configuration runs on it, and no configuration sees
  it.
- A configuration runs in a sandbox that holds only the brief and an
  empty repository, with network access only to package registries. The
  grader copies the finished repository out and runs the acceptance
  suite elsewhere, through the product's surface, so the suite is never
  on a path the agent can reach.
- Fixtures stay private, and each has paraphrased variants that rotate
  between releases. A score that holds on old fixtures and drops on new
  ones marks contamination.
- Graders are deterministic where they can be: hidden tests, linters
  and checkers. Prose is graded by a model against a rubric, calibrated
  on runs a person graded.
- Each release records the results beside the previous release's. When
  a part's gain over the configuration without it falls within the
  spread across two model releases, the report proposes cutting or
  shrinking it.

*Why* ablation: a part's value is the difference it makes, and only a
run without it shows the difference. The seams (§spec:checked-seams,
§spec:builder-contract) are what let a configuration leave one part out.

*Why* follow-up change requests: theory claims later features cost about
what early ones did. One task from a blank repository cannot show that.

*Why* hidden acceptance suites: a configuration that sees its grader
learns to pass it.

Rejected alternatives:

- **Run the benchmark on every PR.** Rejected: each run spends a model's
  full build of several fixtures, many times over. Contract tests cover
  each PR.
- **A model judges the whole result.** Rejected: a judge's verdict
  drifts with the judge's own model, and hidden tests do not.

Tradeoffs accepted:

- Each release spends tokens on the benchmark.
- Four fixtures sample the space of projects. A part can help on
  projects they don't cover, and the benchmark will not show it.

## Spec fidelity §spec:spec-fidelity
*Status: not started*

Compression shrank each SPEC section once its code landed, so that people
and agents could read the spec within their limits. It cut two kinds of
detail: detail the code repeats, which drifts unless something checks it,
and boundary behavior, such as edge cases and the project's own formats.
Without the second, no one can rebuild a part from the governance
documents, and nothing checks that the spec and the code still agree.
§req:rebuildable-from-docs

A reader of a large spec reads one section and the sections it cites,
found by slug (§spec:heading-addressing), and a package's governance
travels with the package (§spec:directory-scoped-governance). Size is a
matter of navigation, so settling removes only what drifts.

When a section's code lands, `/compose:plan` **settles** it:

| Content | On settling |
| --- | --- |
| Intent and rationale: the *Why*, rejected alternatives, tradeoffs | Kept. Changed only when the decision changes. |
| Boundary behavior: observable behavior, the project's own formats, error behavior, state machines, edge cases a user can reach | Kept at full detail. A format another body defines is cited, not copied. |
| Internal steps: algorithms, module layout, pseudocode | Removed. Where a step was a decision, the decision and its reason stay. |
| Plan-time text: sequencing, migration steps, open questions | Removed. Git holds it. |
| An approved difference between the build and the plan | Written into the section in the PR that makes it. |

Observable behavior:

- A PR that changes observable behavior changes the section that states
  it, in the same PR. A PR that changes a section's observable behavior
  without code that implements it leaves the section `in progress`.
- Each acceptance check cites the section whose behavior it checks.
  `/notation:lint` reports each observable behavior of a `complete`
  section that no check cites, and each check that cites a slug no
  section carries.
- `/notation:lint` reports each success criterion in REQUIREMENTS.md that
  no SPEC section cites, and each SPEC section that cites no requirement.
- A drift audit reads a section, the code that implements it and its
  checks, and reports each contradiction with the section, file and
  line. It runs in CI on the sections a PR changes, and on the whole
  repository from `/theory:audit`.
- The spec states each rule once, and the checks hold its examples.
- A clean-room rebuild eval (§spec:measured-value) gives an agent the
  governance documents for one section or package, and no code or
  checks. It builds the part in a sandbox, and the part's acceptance
  checks run against the rebuild. Each failing check names a gap in the
  spec, which a PR closes.

*Why* keep boundary behavior: it is what a second implementation needs,
and what an outside reviewer checks. Code shows how one implementation
behaves, which is not the same as what was intended.

*Why* acceptance checks carry the precision: a check runs, and a
sentence does not. The spec states the rule a person can read, and the
checks pin its cases. Together they are the rebuild kit.

*Why* a rebuild eval: "rebuildable from the documents" is a claim until
something rebuilds from them. Failing checks show where the spec is
thin, section by section.

Rejected alternatives:

- **Keep compressing.** Rejected: it removes the boundary detail a
  rebuild needs, to save a read that slugs already save.
- **Keep every planning detail.** Rejected: internal steps drift from
  the code, and plan-time text describes a state that no longer exists.
- **The spec alone, with no checks, as the rebuild kit.** Rejected:
  prose precise enough to pin every case is a second copy of the tests,
  and nobody reads it.

Tradeoffs accepted:

- SPEC.md grows with each settled section.
- Each acceptance check carries a citation, and each observable behavior
  needs a check before its section is `complete`.
- Rebuild evals spend tokens per package, so they run per release on a
  sample, not per PR.
