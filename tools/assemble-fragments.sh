#!/usr/bin/env bash
# Assemble canonical fragments and template copies into the plugins.
#
# Cross-plugin fragment assembly (SPEC §spec:plugin-packaging): installed
# plugins are copied into ~/.claude/plugins/cache/ and cannot read files
# outside their own directory, so shared content must physically live inside
# each plugin. Hand-duplication drifts; this script keeps one canonical
# source and writes it into every consumer between marker comments.
#
# CONSUMERS syncs marked regions; COPIES syncs whole files and MIRRORS whole
# directories — the release-please scaffold templates and the Vale prose
# styles, whose canonical source is symphonize's own dogfooded
# .github/workflows/*, .vale.ini and styles/ (SPEC §spec:scaffold-freshness).
#
# Idempotent: running it when everything is in sync produces no changes.
# CI runs it then `git diff --exit-code` to fail on drift (see
# .github/workflows/ci.yml). Local fix on drift: run this script and commit.
#
# Usage: tools/assemble-fragments.sh
set -euo pipefail

# Resolve repo root from this script's location so the tool works regardless
# of the caller's working directory.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
FRAGMENTS_DIR="${REPO_ROOT}/fragments"

# Consumer registry: "fragment_name|relative/path/to/consumer.md".
# Each consumer wraps the assembled region in:
#   <!-- assembled:<fragment_name> --> ... <!-- /assembled:<fragment_name> -->
# Everything outside the markers is hand-authored and untouched.
CONSUMERS=(
  "governance-root|plugins/compose/skills/discover/SKILL.md"
  "governance-root|plugins/compose/skills/plan/SKILL.md"
  "governance-root|plugins/compose/skills/roadmap/SKILL.md"
  "governance-root|plugins/conduct/skills/next/SKILL.md"
  "governance-root|plugins/notation/skills/lint/SKILL.md"
  "governance-root|plugins/conduct/skills/clean/SKILL.md"
  "prose-style|plugins/compose/skills/discover/SKILL.md"
  "prose-style|plugins/compose/skills/plan/SKILL.md"
  "prose-style|plugins/compose/skills/roadmap/SKILL.md"
  "roadmap-ranking|plugins/compose/skills/roadmap/SKILL.md"
  "roadmap-ranking|plugins/compose/skills/triage/SKILL.md"
  "spec-compression|plugins/compose/skills/plan/SKILL.md"
  "spec-compression|plugins/conduct/skills/clean/SKILL.md"
  "spec-compression|plugins/conduct/protocols/batch-agent.md"
  "architecture-baseline|plugins/compose/skills/plan/SKILL.md"
  "architecture-baseline|plugins/compose/skills/review/SKILL.md"
  "architecture-baseline|plugins/conduct/protocols/batch-agent.md"
)

# Whole-file copy registry: "canonical/source|plugin/destination".
# Only workflows an adopter can use verbatim belong here; the template
# directory documents the exceptions.
COPIES=(
  ".github/workflows/release-please.yml|plugins/notation/templates/release-please/release-please.yml"
  ".github/workflows/auto-merge-release.yml|plugins/notation/templates/release-please/auto-merge-release.yml"
  ".vale.ini|plugins/notation/templates/vale/.vale.ini"
  "styles/Requirements/FillerPhrases.yml|plugins/notation/templates/vale/styles/Requirements/FillerPhrases.yml"
  "styles/Requirements/MustDeprecated.yml|plugins/notation/templates/vale/styles/Requirements/MustDeprecated.yml"
  "styles/Requirements/OrdinalHeadings.yml|plugins/notation/templates/vale/styles/Requirements/OrdinalHeadings.yml"
  "styles/Requirements/WillDeprecated.yml|plugins/notation/templates/vale/styles/Requirements/WillDeprecated.yml"
)

# Whole-directory mirror registry: "canonical/dir|plugin/dir". For a vendored
# style package, whose file set changes with each upstream release: the
# destination is replaced, so a rule upstream drops leaves the template too.
MIRRORS=(
  "styles/Google|plugins/notation/templates/vale/styles/Google"
  "styles/House|plugins/notation/templates/vale/styles/House"
)

# assemble FRAGMENT_NAME TARGET_FILE
# Replaces the content between the fragment's markers in TARGET_FILE with the
# canonical fragment. Fails loudly if a marker is missing or unbalanced.
assemble() {
  local fragment_name="$1"
  local target_rel="$2"
  local target="${REPO_ROOT}/${target_rel}"
  local fragment_file="${FRAGMENTS_DIR}/${fragment_name}.md"
  local open_marker="<!-- assembled:${fragment_name} -->"
  local close_marker="<!-- /assembled:${fragment_name} -->"

  if [ ! -f "$fragment_file" ]; then
    echo "error: missing canonical fragment: ${fragment_file}" >&2
    exit 1
  fi
  if [ ! -f "$target" ]; then
    echo "error: missing consumer file: ${target}" >&2
    exit 1
  fi

  local open_count close_count
  open_count="$(grep -cF "$open_marker" "$target" || true)"
  close_count="$(grep -cF "$close_marker" "$target" || true)"
  if [ "$open_count" != "1" ] || [ "$close_count" != "1" ]; then
    echo "error: ${target_rel} must contain exactly one '${open_marker}'" \
         "and one '${close_marker}' (found ${open_count} open," \
         "${close_count} close)" >&2
    exit 1
  fi

  # Rewrite the file: keep everything up to and including the open marker,
  # emit the canonical fragment, then resume from the close marker onward.
  # awk handles arbitrary marker content without shell-escaping the body.
  local tmp
  tmp="$(mktemp)"
  awk -v openm="$open_marker" -v closem="$close_marker" \
      -v frag="$fragment_file" '
    $0 == openm {
      print
      while ((getline line < frag) > 0) print line
      close(frag)
      skip = 1
      next
    }
    $0 == closem { skip = 0 }
    !skip { print }
  ' "$target" > "$tmp"

  mv "$tmp" "$target"
  echo "assembled ${fragment_name} -> ${target_rel}"
}

# copy_template SOURCE TARGET
# Copies a canonical workflow verbatim into its plugin template slot.
copy_template() {
  local source_rel="$1"
  local target_rel="$2"
  local source="${REPO_ROOT}/${source_rel}"
  local target="${REPO_ROOT}/${target_rel}"

  if [ ! -f "$source" ]; then
    echo "error: missing canonical source: ${source}" >&2
    exit 1
  fi

  cp -- "$source" "$target"
  echo "copied ${source_rel} -> ${target_rel}"
}

# mirror_dir SOURCE TARGET
# Replaces TARGET with a verbatim copy of the canonical directory SOURCE.
mirror_dir() {
  local source_rel="$1"
  local target_rel="$2"
  local source="${REPO_ROOT}/${source_rel}"
  local target="${REPO_ROOT}/${target_rel}"

  if [ ! -d "$source" ]; then
    echo "error: missing canonical directory: ${source}" >&2
    exit 1
  fi

  rm -rf -- "$target"
  mkdir -p -- "$target"
  cp -R -- "$source/." "$target/"
  echo "mirrored ${source_rel}/ -> ${target_rel}/"
}

for entry in "${CONSUMERS[@]}"; do
  fragment_name="${entry%%|*}"
  target_rel="${entry#*|}"
  assemble "$fragment_name" "$target_rel"
done

for entry in "${COPIES[@]}"; do
  source_rel="${entry%%|*}"
  target_rel="${entry#*|}"
  copy_template "$source_rel" "$target_rel"
done

for entry in "${MIRRORS[@]}"; do
  source_rel="${entry%%|*}"
  target_rel="${entry#*|}"
  mirror_dir "$source_rel" "$target_rel"
done

echo "done"
