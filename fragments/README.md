# Canonical fragments

Single-source content assembled into multiple plugin skill files.

## Why

Installed plugins are copied into `~/.claude/plugins/cache/` and cannot read
files outside their own directory — `../` into a sibling plugin dangles at
cache-copy time (SPEC §spec:plugin-packaging). Shared content must therefore
physically live inside each plugin. Hand-duplication drifts. Each fragment
here is the one source of truth; `tools/assemble-fragments.sh` writes it into
every consumer, and CI fails when a committed copy drifts.

## Fragments

- **governance-root.md** — the governance-root resolution algorithm (walk up
  from CWD to the nearest ancestor containing SPEC.md; fall back to the repo
  root). Consumed by `compose` (`discover`, `plan`, `roadmap`) and `conduct`
  (`next`).
- **prose-style.md** — the writing contract every governance document is held
  to: IEEE modal verbs in requirements, filler phrases, terseness and term
  discipline, with sources. Consumed by the commands that write governance
  prose — `compose` (`discover`, `plan`, `roadmap`).
- **spec-compression.md** — what a completed spec section retains and removes,
  and the thumb heuristic. Consumed by `compose` (`plan`) and `conduct`
  (`clean`, `batch-agent`).
- **architecture-baseline.md** — the architecture principles every
  project meets from its first commit, each with a test and a default
  mechanism (SPEC §spec:architecture-baseline). Consumed
  by `compose` (`plan`, `review`) and `conduct` (`protocols/batch-agent.md`).
- **roadmap-ranking.md** — how a run that adds work ranks the whole
  roadmap, sweeps the queue and lists its changes in the PR body
  (SPEC §spec:roadmap-ranking). Consumed by `compose` (`roadmap`,
  `triage`).

Mood is deliberately *not* in `prose-style.md`. SPEC.md is declarative,
ROADMAP.md imperative, REQUIREMENTS.md the user's language — that is the one
rule which legitimately differs per document, so each command states its own
in the format section outside the markers.

## Markers

Each consumer delimits the assembled region with HTML comments:

```markdown
<!-- assembled:governance-root -->
... canonical content, overwritten by the build ...
<!-- /assembled:governance-root -->
```

Everything outside the markers is hand-authored and untouched by the build —
including each skill's own surrounding context (the section heading, the
intro sentence, the per-skill list of files read and written, and the
upstream-context paragraph), which legitimately varies per command.

## Build

```sh
tools/assemble-fragments.sh
```

Idempotent. The consumer registry lives in the script's `CONSUMERS` array;
add a `fragment|path` entry to enroll a new file. CI runs the build then
`git diff --exit-code`, so a drifted committed file fails the job. The fix is
the same command: run `tools/assemble-fragments.sh` and commit.
