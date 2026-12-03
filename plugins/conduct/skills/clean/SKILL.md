---
name: clean
argument-hint: [--lite | --full]
description: Cleans up after executing batch workstreams
---

Resolve the governance root before operating:

<!-- assembled:governance-root -->
1. Walk up from the current working directory to find the nearest
   ancestor directory containing SPEC.md.
2. If no ancestor contains SPEC.md, fall back to the repository root.
<!-- /assembled:governance-root -->

Two modes: `--lite` and `--full`. If no flag is passed, use `--full`.
Callers that want the minimal path pass `--lite` explicitly —
`/conduct:orchestrate` does so before starting its loop.

## Lite mode (minimal between-iteration cleanup)

`/conduct:next` pre-flight handles git fetch, branch pruning, and
worktree removal. Lite mode exists for anything `/conduct:next`
doesn't cover — e.g., manual cleanup between interactive
`/conduct:next` calls.

1. Fetch origin, prune remote-tracking branches (`git fetch --prune`).
2. Delete local branches tracking pruned remotes.
3. Remove completed worktrees from `.claude/worktrees/` and their
   backing git worktrees.
4. Report what was cleaned.

Do NOT update governance docs, run verification, or sync chezmoi.

## Full mode (post-merge cleanup)

Run after PRs merge to the integration trunk — either after a single
batch or after reviewing every PR an orchestration loop produced.

Resolve the **trunk** — the branch finished work lands on — from the
repository's own default branch; do not hardcode `main`:

```sh
trunk="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's@^origin/@@')"
[ -z "$trunk" ] && trunk="$(gh repo view --json defaultBranchRef -q .defaultBranchRef.name 2>/dev/null)"
[ -z "$trunk" ] && trunk=main
```

Use `$trunk` and `origin/$trunk` wherever the trunk is referenced
below. For symphonize's own repository this resolves to `main`.

Never run `git stash` under any circumstance. Stashes created by
branch-switching during cleanup accumulate silently — the pop or
drop never happens.

### 0. Dirty-state guard

Before any other work, check for uncommitted changes:

```sh
git status --porcelain
```

- If the only dirty files are generated lock files (`pubspec.lock`,
  `package-lock.json`, `yarn.lock`, `pnpm-lock.yaml`,
  `Podfile.lock`, `Gemfile.lock`, `Cargo.lock`, `poetry.lock`,
  `go.sum`), restore them (`git restore <file>` for each) and
  proceed.
- If other files are dirty, print the `git status` output as a
  warning and abort. Tell the user to resolve uncommitted changes
  before re-running `/conduct:clean --full`.

Do not stash, force-checkout, or silently discard uncommitted work.

### 1. Git housekeeping

- Fetch origin.
- Delete local branches whose upstream is gone (`git fetch --prune`,
  then delete local branches tracking pruned remotes).
- Delete remote branches for merged PRs that weren't auto-deleted
  (`gh pr list --state merged --author @me`, then
  `git push origin --delete <branch>` for each). Never delete a
  remote branch whose PR is still open.
- Delete any remaining `.claude/worktrees/` worktree directories
  and their backing git worktrees (`git worktree list`, `git worktree
  remove`).
- Close open sub-agent PRs only after diff-level supersession
  verification. Do not close based on title similarity or topic
  overlap. For each open sub-agent PR (`gh pr list --author @me`):
  1. List unmerged commits (`git log --oneline "$trunk..<branch>"`).
  2. For each unmerged commit, inspect the diff and confirm the
     classes, functions, and files introduced exist in `$trunk`.
  3. If any introduced symbol or file does not exist in `$trunk`,
     the PR is not superseded — leave it open.
  4. Only after all changes are confirmed present in `$trunk`, close
     the PR with a comment citing the merge commit or batch PR
     that landed the work.

### 2. Check out the trunk and fast-forward

Switch to `$trunk` and pull:

```sh
git checkout "$trunk"
git pull --ff-only
```

If fast-forward fails, warn and abort — the trunk has diverged and
needs manual resolution.

Re-run the dirty-state guard (step 0 logic) after checkout. Lock
file drift from switching branches is common — restore lock files,
abort on other dirty files.

### 3. Progress file cleanup

Find and delete `.symphonize-progress.local.md` files across all
governance roots (glob `**/.symphonize-progress.local.md`). The loop
is over — progress state is no longer needed.

### 4. Governance docs

Read SPEC.md, ROADMAP.md, CHANGELOG.md at the governance root, and
recent commit history (`git log --oneline -20`). Check:

- **ROADMAP.md**: no completed workstreams remain. Every bullet
  traces to a SPEC.md gap that is still open. Delete anything
  that shipped.
- **SPEC.md**: status lines match reality. Sections whose last
  workstream just merged should move to `complete` or
  `in progress`. Compress any newly completed section per the
  compression contract below.
- **CHANGELOG.md**: `[Unreleased]` section reflects what merged
  since the last release. If release-please manages this, verify
  it will pick up the new commits.
- Run `/notation:lint` and fix any violations before committing.

`/compose:plan` writes sections compressed. Completion triggers one
more pass under the same contract, which removes detail implementation
made redundant:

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

Commit governance doc changes to a `docs/post-merge-cleanup` branch
and open a PR (or push directly to the trunk if the project allows).

### 5. Verify

Run verification against the trunk — not a branch. The quality gate is
zero failures and zero warnings — the only sustainable baseline. A
"pre-existing" failure is not an excuse: every known failure that
ships becomes invisible within a session, and within two batches the
failure count drifts so real regressions hide behind the noise floor.

- Run the project's analysis tool — zero warnings.
- Run the project's test suite — zero failures.
- `git log --oneline -5` — confirm HEAD is the clean trunk.
