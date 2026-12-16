---
name: init
description: Scaffold governance files and CI workflows into a project
---

Scaffold the governance file loop and CI workflows into the current
project. Idempotent — skip files that already exist, warn on each
skip.

## Governance root resolution

Resolve the governance root before creating files:

1. The governance root is the current working directory (CWD).
   When run from a subdirectory (e.g., `packages/auth/`), scaffold
   governance files there — not at the repo root.
2. CI workflows and git hooks always go at the repo root (they are
   repo-level, not package-level). If CWD is not the repo root,
   skip CI workflow and git hook scaffolding with a note:
   `skip: CI workflows and hooks (package-level init — configure
   at repo root)`.

## Files to scaffold

### Governance files

Create at the governance root (CWD):

- **SPEC.md** — skeleton:
  ```markdown
  # <project-name> — Specification

  <!-- Each ## section carries a §spec:slug suffix (title then slug). -->
  <!-- Headings deeper than ## may carry a slug — required only to make -->
  <!-- them referenceable. -->

  ## <first section> §spec:<slug>
  *Status: not started*

  <!-- Describe the desired behavior of this section. -->
  ```
- **ROADMAP.md** — skeleton:
  ```markdown
  # <project-name> — Roadmap

  <!-- Sections in build-dependency order. Each ## section carries a -->
  <!-- §road:slug suffix (title then slug). Workstreams are ### headings -->
  <!-- in suffix form: ### <Title> §road:<slug>. -->

  ## <first section> §road:<slug>

  ### <first workstream> §road:<slug>
  ```
- **REQUIREMENTS.md** — skeleton:
  ```markdown
  # <project-name> — Requirements

  <!-- Problem-space document. Each ## section carries a §req:slug suffix -->
  <!-- (title then slug). Run /compose:discover to populate through a -->
  <!-- structured interview. -->

  ## <first section> §req:<slug>
  ```
- **CHANGELOG.md** — skeleton:
  ```markdown
  # Changelog

  All notable changes to this project will be documented in this file.

  The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
  and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

  ## [Unreleased]
  ```

### Lint config

- **.markdownlint.json** — default config:
  ```json
  {"MD013": false, "MD024": false, "MD036": false}
  ```

### Prose linting (Vale)

Copy `${CLAUDE_PLUGIN_ROOT}/templates/vale/` into the governance root:
`.vale.ini` and the `styles/Requirements/` and `styles/House/`
directories. Add `styles/Google/` to `.gitignore`: `.vale.ini` lists the
Google style under `Packages`, pinned to a release, and `vale sync`
installs it there. The governance lint syncs before it runs.

The templates are the canonical rules verbatim — symphonize's own
dogfooded config, kept in
sync by `tools/assemble-fragments.sh` (§spec:scaffold-freshness), so
this command never carries a second copy to drift from.

What the four rules enforce, and why:

- **MustDeprecated** (error) — `must` in a requirement. The IEEE SA
  Standards Style Manual deprecates it for stating requirements: `shall`
  marks a requirement, `should` a recommendation, `may` permission. The
  rule checks list items in REQUIREMENTS.md, because a requirement there
  is a list item. Prose keeps IEEE's allowance for `must` in an
  unavoidable situation.
- **WillDeprecated** (error) — `will` in a requirement, where it predicts
  instead of requiring. Same scope as MustDeprecated; prose keeps `will`
  for a statement of fact.

Neither modal rule runs on SPEC.md. A spec is declarative: it describes
what the system does, and obligation belongs in REQUIREMENTS.md.
- **FillerPhrases** (warning) — six phrases that carry no information
  (`in order to`, `due to the fact that`, and kin).
- **OrdinalHeadings** (warning) — a heading numbered in prose
  (`### Stage 1 — envelope check`). Warning, not error: the number may
  describe the system rather than the document's structure, and only an
  author can tell which.

README.md and CONTRIBUTING.md take the reader-facing register
(§spec:prose-register): the Google developer documentation style,
installed from upstream by `vale sync`, plus the House style for what
Google leaves unchecked. All four House rules warn:

- **EmDashes** — more than one em-dash in a paragraph.
- **SentenceLength** — a sentence over 35 words.
- **History** — narration of a retired design (`previously`,
  `was replaced`). A README states the current shape.
- **Filler** — words that pad a sentence (`simply`, `just`).

`Google.EmDash` is off, since it checks spacing and House checks count,
and `Google.Timeless` is raised to a warning. Google's own error-level
rules, such as `Latin` (`e.g.`) and `Quotes`, fail the gate, so run
`vale sync` and then Vale over an existing README before the first push.

Prose linting is opt-in. A project without `.vale.ini` skips the check
in both the script and CI.

### CI workflows

Create under `.github/workflows/`:

- **governance-lint.yml** — caller workflow:
  ```yaml
  name: Governance Lint
  on:
    push:
      branches: [main]
    pull_request:

  jobs:
    lint:
      uses: repentsinner/symphonize/.github/workflows/governance-lint.yml@notation--v0
      with:
        readme-type: ""
  ```
  Ask the user whether their project is a `library` or `application`
  and set `readme-type` accordingly. Leave empty if they decline.

  Either type requires only Installation/Getting started, Usage and
  License headings. The profile is deliberately small: a README is an
  executive summary, and the surface, the source tour and the design
  rationale each have a better home (SPEC §spec:readme-profile).

  Pin the `@notation--v0` floating major tag: `governance-lint.yml`
  belongs to the notation plugin, whose coordinated version line is
  pre-1.0, so the adopter-facing major ref is `notation--v0` (not `v1`).
  `update-major-tag.yml` moves this tag forward on each notation release.

Also create `.github/dependabot.yml`. The scaffolded workflows are the
project's copies to maintain, and their action pins go stale; Dependabot
is what keeps them current:

```yaml
version: 2
updates:
  - package-ecosystem: "github-actions"
    directory: "/"
    schedule:
      interval: "weekly"
```

If the file exists, add the `github-actions` entry only when it is
missing; leave every other entry alone.

### Release automation

Each option's templates live at
`${CLAUDE_PLUGIN_ROOT}/templates/<tool>/`. Copy the files its section
below names, verbatim — nothing else in that directory is a template.

#### Detect before prompting

Read repo state first and skip the prompt when it already answers:

- `.flywheel.yml` present → flywheel.
- `release-please-config.json` present → release-please.
- Neither → prompt.

On a detected choice, print
`detected release automation: <tool>` and scaffold only the missing
files of that tool's set. Switching tools is not a prompt outcome —
tell the adopter to remove the old config first.

#### Prompt

When nothing is detected, ask: "How should releases be cut from
conventional commits?" Offer flywheel (default), release-please, and
manual. Take flywheel when the adopter accepts the default or the run
is unattended.

- **flywheel** — per-PR auto-merge by commit type, release on push to
  a managed branch. Fits single-package projects.
- **release-please** — accumulates commits into a release PR. Fits
  monorepos needing linked versions across packages.
- **manual** — no release automation. Edit CHANGELOG.md and tag by
  hand.

#### flywheel

Copy from `templates/flywheel/`:

- `.flywheel.yml` → the repository root. If the repo's default branch
  is not `main`, rename the branch entry to match.
- `flywheel-pr.yml`, `flywheel-push.yml` → `.github/workflows/`.

Report the remaining setup as manual steps — they need repo admin and
`gh`, so do not run them:

1. Install a GitHub App with Contents, Pull requests, Issues, and
   Checks read/write, then store its id as the repository **variable**
   `FLYWHEEL_GH_APP_ID` and its private key as the **Actions secret**
   `FLYWHEEL_GH_APP_PRIVATE_KEY`. Registering that key in the
   **Dependabot** secret store as well is a separate decision: it is what
   lets Dependabot's `chore(deps)` PRs auto-merge unreviewed, including
   bumps to the flywheel pin itself. Leave it unregistered to keep the
   review gate.
2. Enable "Allow auto-merge" in repository settings.
3. Grant the App a branch-protection bypass on managed branches —
   without it, flywheel cannot push its release commit or tag.

State the trust this buys: flywheel is a third-party action, and steps 1
and 3 hand it a private key plus the standing to write the default branch
unreviewed. The templates pin it by commit SHA so its repository cannot
repoint that credential at new code; review each bump.

<https://github.com/point-source/flywheel> carries a setup script that
automates the three steps. Say it exists, say it provisions the App, and
tell the adopter to read it before running it — do not run it here.

#### release-please

Copy from `templates/release-please/`:

- `release-please.yml`, `auto-merge-release.yml`,
  `update-major-tag.yml` → `.github/workflows/`.

Then generate `release-please-config.json` and
`.release-please-manifest.json` with the project's current version (read
from `package.json`, `pubspec.yaml`, `.claude-plugin/plugin.json`, or
default to `0.1.0`).

The workflows authenticate through a GitHub App. Report as a manual
step: store the App id as `RELEASE_BOT_APP_ID` and its private key as
`RELEASE_BOT_PRIVATE_KEY`, both repository secrets.

#### manual

Scaffold no release-automation files. CHANGELOG.md still gets its
`[Unreleased]` section from the governance-file step above.

### Git hooks

Create `.githooks/pre-commit`:

```bash
#!/usr/bin/env bash
set -uo pipefail

# Lint when a governance file is staged at any depth.
# The shared script uses Git to select files through the ignore rules.
staged=$(git diff --cached --name-only)
if ! echo "$staged" | grep -qE '(^|/)(SPEC|ROADMAP|README|REQUIREMENTS|CHANGELOG)\.md$'; then
  exit 0
fi

# The contract has one executable form, bundled with the notation plugin
# (SPEC §spec:governance-lint), so the hook runs that rather than holding a
# second copy of the checks. A git hook runs outside Claude Code, where
# ${CLAUDE_PLUGIN_ROOT} is unset, so the installed plugin cache is searched
# instead. GOVERNANCE_LINT overrides the search.
#
# Every installed version stays in the cache, so the hook runs the highest
# one: fields compare as numbers (0.2.10 above 0.2.9), and a flat install
# ranks below a versioned one. A `<version>-<commit>` directory is the copy
# Claude Code activates for that release, so it outranks only its bare
# `<version>` directory. The Codex cache is searched by the same rule.
script="${GOVERNANCE_LINT:-}"
if [ -z "$script" ]; then
  script=$(
    for candidate in \
      "$HOME"/.claude/plugins/cache/*/notation/scripts/governance-lint.sh \
      "$HOME"/.claude/plugins/cache/*/notation/*/scripts/governance-lint.sh \
      "$HOME"/.codex/plugins/cache/*/*/*/plugins/notation/scripts/governance-lint.sh
    do
      [ -x "$candidate" ] || continue
      version=""
      IFS=/ read -ra parts <<< "${candidate#*/plugins/cache/}"
      for part in "${parts[@]}"; do
        [[ $part =~ ^[0-9]+(\.[0-9]+)*(-.+)?$ ]] && version="$part"
      done
      IFS=. read -r major minor patch _ <<< "${version%%-*}"
      # Not `case`: bash 3.2, /bin/bash on macOS, misparses its `)` in `$( … )`.
      suffixed=0; [[ $version == *-* ]] && suffixed=1
      printf '%s\t%s\t%s\t%s\t%s\n' \
        "${major:-0}" "${minor:-0}" "${patch:-0}" "$suffixed" "$candidate"
    done | sort -t "$(printf '\t')" -k1,1n -k2,2n -k3,3n -k4,4n | tail -n 1 | cut -f5-
  )
fi

# Plugin absent: this checkout gets no early warning, which is a worse commit
# experience but not a wrong one. CI runs the same script and is the authority.
if [ -z "$script" ] || [ ! -x "$script" ]; then
  echo "pre-commit: notation plugin not found, skipping governance lint (CI still enforces it)" >&2
  exit 0
fi

# CI checks the README heading profile its caller workflow passes as
# `readme-type`, so the hook reads it from there to run the same contract.
# Empty skips the profile, as it does in CI.
readme_type=$(
  sed -nE "s/.*readme-type:[[:space:]]*[\"']?(library|application).*/\1/p" \
    "$(git rev-parse --show-toplevel)"/.github/workflows/*.y*ml 2>/dev/null |
    head -n 1
)

# Git hooks run with a minimal PATH and do not inherit an interactive shell,
# so tools installed under $HOME are absent even when they work in a terminal.
# Prime PATH with the usual places so the script resolves its linters instead
# of skipping them: ~/.local/bin carries rumdl, uv and mise, and the
# version-manager directories carry npx.
for dir in \
  "$HOME"/.local/bin \
  "$HOME"/.cargo/bin \
  "$HOME"/.nvm/versions/node/*/bin \
  "$HOME"/.volta/bin \
  "$HOME"/.local/share/fnm/node-versions/*/installation/bin \
  /opt/homebrew/bin \
  /usr/local/bin
do
  [ -d "$dir" ] || continue
  case ":${PATH}:" in
    *":${dir}:"*) ;;
    *) PATH="${dir}:${PATH}" ;;
  esac
done
export PATH

# No --require-tools: the script skips a check whose tool is absent and runs
# the rest, so a missing linter reports a notice instead of blocking the
# commit. A real contract violation still fails, which is the point of a hook.
exec "$script" --readme-type "$readme_type"
```

Then activate hooks for this checkout:

```bash
git config core.hooksPath .githooks
```

The hook scripts live in `.githooks/` (tracked). Activation is
per-checkout via `core.hooksPath` — git intentionally does not
auto-run hooks on clone. Consumers who fork the repo opt in by
running `/notation:init` in their checkout.

CI remains the backstop for contributors who haven't activated
hooks.

## Behavior

1. Resolve the governance root per § Governance root resolution above.
2. Read the project name from the repo directory name or manifest.
3. For each file above, check if it exists at the governance root.
   If it does, print `skip: <path> (already exists)` and move on.
4. Create any missing governance files at the governance root. The Vale
   config and styles are copied from `${CLAUDE_PLUGIN_ROOT}/templates/vale/`
   rather than written out here.
5. If CWD is the repo root, also scaffold CI workflows and hooks:
   a. Create `.github/workflows/governance-lint.yml` and
      `.github/dependabot.yml`.
   b. Resolve the release-automation tool per § Release automation and
      copy its templates.
   c. Create `.githooks/pre-commit` and make it executable.
   d. Run `git config core.hooksPath .githooks` to activate hooks.
6. If CWD is not the repo root, skip CI workflows, release automation,
   and hooks with a note.
7. Run `/notation:lint` to validate the result.
8. Print a summary of created and skipped files, the release-automation
   tool used, and any manual setup steps it needs.

Do NOT commit. Leave the files unstaged so the user can review
and commit when ready.

$1
