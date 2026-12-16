#!/usr/bin/env bash
# Behavior tests for the House Vale style (SPEC §spec:prose-register).
#
# Unlike the governance-lint tests, these run a real Vale: a rule's regex and
# scope are the behavior under test, and a stub would test nothing. Each rule
# has a fixture it shall flag and a fixture it shall leave alone, under
# tools/prose-style-fixtures/House/<Rule>/{flagged,clean}.md.
#
# Usage: tools/test-prose-styles.sh   (needs vale on PATH)
set -u

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
FIXTURES="${SCRIPT_DIR}/prose-style-fixtures/House"
RULES=(EmDashes SentenceLength History Filler)

if ! command -v vale >/dev/null 2>&1; then
  echo "error: vale is not on PATH" >&2
  exit 2
fi
echo "engine: $(vale --version)"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# One rule at a time, so a fixture proves its own rule and is not passed or
# failed by a neighbour's finding.
pass=0
fail=0
for rule in "${RULES[@]}"; do
  for kind in flagged clean; do
    fixture="${FIXTURES}/${rule}/${kind}.md"
    if [ ! -f "$fixture" ]; then
      echo "FAIL - ${rule}/${kind}: fixture missing"
      fail=$((fail + 1))
      continue
    fi
    printf 'StylesPath = %s\nMinAlertLevel = suggestion\n[*.md]\nBasedOnStyles = House\n' \
      "${REPO_ROOT}/styles" > "${work}/.vale.ini"
    out="$(cd "$work" && vale --no-exit --output=line \
      --filter=".Name == \"House.${rule}\"" "$fixture" 2>&1)"
    count="$(printf '%s' "$out" | grep -c "House.${rule}" || true)"
    if [ "$kind" = flagged ] && [ "$count" -gt 0 ]; then
      echo "ok   - House.${rule} flags ${kind}.md (${count})"
      pass=$((pass + 1))
    elif [ "$kind" = clean ] && [ "$count" -eq 0 ] && ! printf '%s' "$out" | grep -qiE 'error|E[0-9]{3}'; then
      echo "ok   - House.${rule} passes ${kind}.md"
      pass=$((pass + 1))
    else
      echo "FAIL - House.${rule} on ${kind}.md: ${count} finding(s)"
      printf '%s\n' "$out" | sed 's/^/       /'
      fail=$((fail + 1))
    fi
  done
done

echo
echo "${pass} passed, ${fail} failed"
[ "$fail" -eq 0 ]
