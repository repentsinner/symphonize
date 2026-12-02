# symphonize

Product and project management for agent-built software, on
[Claude Code](https://docs.anthropic.com/en/docs/claude-code) and Codex.

You know your problem, and a coding agent can write the code. Between the
two of you, nobody asks what the problem is or where it ends, and nobody
sequences the work so each piece connects to something a user can see.
Symphonize does both. It interviews you about your own field and records
what you know as requirements, a spec and a roadmap. Then it runs agents
through that roadmap in thin slices, each one a PR you can review.

You answer questions, make the technical decisions, and review the
results. The governance files constrain the agents at each stage, which
makes the output loosely deterministic — predictable enough to review
confidently, flexible enough for a real codebase.

> [REQUIREMENTS.md](REQUIREMENTS.md) — the problem.
> [SPEC.md](SPEC.md) — the design and its rationale.
> [ROADMAP.md](ROADMAP.md) — what is not built yet.

## Governance files

Four files at the repo root, each written by exactly one command:

| File | Role | Written by |
|---|---|---|
| `REQUIREMENTS.md` | Problem space. What users need, and why. | `/compose:discover` |
| `SPEC.md` | Target state. What the system does, and why. | `/compose:plan` |
| `ROADMAP.md` | Work queue. What remains to close the gap. | `/compose:roadmap` |
| `CHANGELOG.md` | Release history, in [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) format. | release automation |

Each command reads its upstream deliverables and writes one file, so the
documents drive the work rather than trailing it. Enter the pipeline at
any point — commands apply backpressure, filling small gaps inline and
recommending the upstream command for large ones.

Namespaced slugs (`§req:`, `§spec:`, `§road:`) carry references between
the files, and `governance-lint` fails a dangling one. They live in the
repository rather than in Issues because a file is one tool call where an
issue is an API round trip, and because the spec that was true when a
commit was made stays visible in that commit's checkout — at the cost of
labels, milestones and browser-friendly triage (§spec:governance-in-repo).

## How those files are written

The four files are held to one writing standard, because a governance
document a reader distrusts is one they stop reading. Half of it is
mechanical and half is judgement, and the split is deliberate
(§spec:prose-linting).

The mechanical half is [Vale](https://vale.sh), which `/notation:init`
scaffolds as four rules over SPEC.md and REQUIREMENTS.md:

| Rule | REQUIREMENTS.md | SPEC.md | What it catches |
|---|---|---|---|
| `MustDeprecated` | error, in list items | off | `must` in a requirement — [IEEE SA](https://standards.ieee.org/) reserves `shall` for a requirement, `should` for a recommendation, `may` for permission |
| `WillDeprecated` | error, in list items | off | `will` in a requirement, where it predicts instead of requiring |
| `FillerPhrases` | warning | warning | `in order to`, `due to the fact that`, and four more that carry no information |
| `OrdinalHeadings` | warning | warning | a heading numbered in prose — address it by its `§` slug instead |

The modal rules check requirements, not every sentence, because the IEEE
rule is narrower than a blanket ban. The manual deprecates `must` and
`will` *for stating requirements*, and permits `must` for an unavoidable
situation and `will` for a statement of fact. Words alone cannot tell
those uses apart, so a requirement takes a form a linter can recognize:
in REQUIREMENTS.md, each requirement is a list item. The rules check
those list items and leave the surrounding prose alone.

SPEC.md carries no modal rules. A spec describes what the system does,
so its sentences are declarative, and the obligation they would carry
belongs in REQUIREMENTS.md. `FillerPhrases` and `OrdinalHeadings` warn
in both files, because each has an honest exception: a filler phrase is
sometimes the clearest phrasing, and only an author can tell an ordinal
that describes the system from one that numbers the document.

A warning is not an exemption. The notation plugin lints governance
prose the moment it is written and reports warnings alongside errors, so
the warning tier is enforced where the fix is free rather than deferred
to review.

The judgement half — terseness, one term per concept, condition before
command — is stated once in `fragments/prose-style.md` and assembled
into every command that writes governance prose, so the rule a linter
enforces and the rule a command teaches are the same sentence rather
than copies free to disagree. It derives from Strunk & White's *The
Elements of Style* (Rule 17, "omit needless words"), the [Google
Developer Documentation Style Guide](https://developers.google.com/style),
and Gernot Heiser's [Notes on Writing](https://gernot-heiser.org/style-guide.html).

Prose linting is opt-in: a project with no `.vale.ini` skips it in both
the local script and CI. The rules ship as `/notation:init` templates
copied from this repository's own config, so the scaffolder cannot hand
you a rule symphonize no longer runs (§spec:scaffold-freshness).

## Plugins

Four plugins, named for a score-and-performance metaphor: a composer
writes the score in a shared **notation**, a **conductor** performs it,
and **symphonize** is the whole work (§spec:governance-schema,
§req:modular-adoption).

```text
            ┌──► compose ──┐
symphonize ─┤              ├──► notation
            └──► conduct ──┘
```

- **notation** — the schema everything builds on: file formats, slug
  grammar, status-line contract, the lint workflow, the scaffolder.
- **compose** — product management, "are we building the right thing":
  produces the governance documents.
- **conduct** — project management, "are we building it right": performs
  them into landed PRs.
- **symphonize** — the umbrella, and the whole-product entry point.

Installing `symphonize` pulls all four. Adopt one layer for a subset —
`notation` alone gives you the schema, linter and scaffolder.

## Usage

Each command resolves under its plugin namespace.

| Command | Description |
|---|---|
| `/notation:init` | Scaffold governance files and CI into a project (one-time) |
| `/notation:lint [type]` | Validate governance files |
| `/compose:discover` | Structured interview → REQUIREMENTS.md |
| `/compose:plan [task]` | Explore design options → SPEC.md sections |
| `/compose:roadmap [section]` | Break sections into thin vertical slices |
| `/compose:triage [issue]` | Route a GitHub issue to the right file |
| `/compose:review [PR]` | Correctness and taste — does it meet its spec |
| `/conduct:next [target]` | Execute the next unblocked workstreams, or land one spec section (`§spec:slug`) as a PR |
| `/conduct:orchestrate` | Loop `/conduct:next` unattended |
| `/conduct:review [PR]` | Integration — conflicts, local checkout, testing |
| `/conduct:clean [--lite\|--full]` | Clean up after batch execution |
| `/symphonize:feedback` | Report a bug to the symphonize project |

## What it expects of your repo

Symphonize is opinionated and works poorly without these (§req:constraints):

- **[Conventional Commits](https://www.conventionalcommits.org/)**, feeding
  [release-please](https://github.com/googleapis/release-please) (or
  [melos](https://melos.invertase.dev/) for monorepos) for semver releases.
- **[Trunk-based development](https://trunkbaseddevelopment.com/)** with
  branch protection — work never lands on the trunk directly. Short-lived
  feature branches per unit of work, created by `/conduct:next` as
  worktrees and pruned by `/conduct:clean`.
- **An authenticated `gh` CLI**, which is how push and PR creation happen.

Execution follows suit: every batch lands on its ROADMAP section's branch
or ends in an explicit failure, never a silent no-op, and one PR per section
carries the finished feature to the trunk (§spec:batch-delivery,
§spec:section-delivery).

## API

Target projects call this reusable workflow via `workflow_call`:

| Workflow | Description |
|---|---|
| `governance-lint.yml` | Markdownlint, SPEC status lines, slug cross-refs, [Vale](https://vale.sh) prose linting, CHANGELOG structure, README headings |

```yaml
# .github/workflows/governance-lint.yml
jobs:
  lint:
    uses: repentsinner/symphonize/.github/workflows/governance-lint.yml@notation--v0
    with:
      readme-type: library  # or "application", or "" to skip
```

`/notation:init` scaffolds that caller, plus the release-automation
templates (`release-please.yml`, `auto-merge-release.yml`,
`update-major-tag.yml`), which are copied rather than called cross-repo.

A README carries only what orients a reader — SPEC §spec:readme-profile
records what belongs there and what belongs in the source instead.

## Installation

### Claude Code

```shell
/plugin marketplace add repentsinner/symphonize
/plugin install symphonize@repentsinner-symphonize
```

Or from source during development:

```bash
claude --plugin-dir /path/to/symphonize
```

Needs `git`, `gh` (authenticated) and a markdown linter on `PATH` —
`rumdl`, or `uvx`/`npx` to fetch one on demand; `vale` when a
`.vale.ini` exists; and Claude Code 2.1.139 or later with hooks enabled
and workspace trust accepted, which `/conduct:orchestrate` needs for its
unattended [`/goal`](https://code.claude.com/docs/en/goal) loop.

### Codex

Add the marketplace and install the plugin:

```shell
codex plugin marketplace add repentsinner/symphonize
codex plugin add symphonize@symphonize
```

Start a new Codex session after installation. The Codex package exposes
11 skills. Invoke them as `$symphonize:notation-init`,
`$symphonize:compose-plan`, `$symphonize:conduct-next`, and so on. The
Claude commands above map to skills with the same group and command name,
joined by a hyphen. The package includes all four groups in one install.

Codex needs `git`, authenticated `gh`, and the same optional prose linters
as Claude Code. `conduct-next` uses a linked git worktree and a Codex
subagent when available. It works in the worktree in the current session
when subagents are unavailable. The Codex package has no automatic
repo-state hook: each workflow checks repository state before it changes
files. Codex has no equivalent of this project's unattended `/goal` loop,
so `conduct-orchestrate` is not included. Run `conduct-next` for each batch.

## License

MIT
