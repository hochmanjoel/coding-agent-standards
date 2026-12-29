#!/usr/bin/env bash
# Tests for agent-docs. Needs only bash and standard Unix tools.
#
# Usage: bash tests/test_agent_docs.sh

set -uo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BIN="$REPO_DIR/agent-docs"
TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

failures=0

fail() { echo "    $*"; return 1; }

# An empty project whose path contains a space, with HOME isolated.
setup() {
  PROJECT="$TMP_ROOT/$1/my project"
  export HOME="$TMP_ROOT/$1/home"
  export AGENT_DOCS_SOURCE="$REPO_DIR"
  mkdir -p "$HOME" "$PROJECT"
  cd "$PROJECT" || return 1
}

test_init_creates_every_doc_and_links_claude_md() {
  bash "$BIN" init > out.txt 2>&1 || fail "init failed: $(cat out.txt)" || return 1
  local template
  for template in "$REPO_DIR"/templates/*.md; do
    cmp -s "$template" "$(basename "$template")" \
      || fail "$(basename "$template") doesn't match its template" || return 1
  done
  [[ "$(readlink CLAUDE.md)" == AGENTS.md ]] || fail "CLAUDE.md isn't a link to AGENTS.md"
}

test_init_never_changes_existing_files() {
  echo "my rules" > AGENTS.md
  echo "my claude rules" > CLAUDE.md
  bash "$BIN" init > out.txt 2>&1 || fail "init failed: $(cat out.txt)" || return 1
  [[ "$(cat AGENTS.md)" == "my rules" ]] || fail "AGENTS.md was changed" || return 1
  [[ ! -L CLAUDE.md && "$(cat CLAUDE.md)" == "my claude rules" ]] \
    || fail "CLAUDE.md was changed" || return 1
  [[ -f DEVELOPMENT.md ]] || fail "missing docs were not created"
}

test_init_does_not_write_through_a_dangling_symlink() {
  ln -s "$HOME/elsewhere.md" TODO.md
  bash "$BIN" init > out.txt 2>&1 || fail "init failed: $(cat out.txt)" || return 1
  [[ ! -e "$HOME/elsewhere.md" ]] || fail "init wrote outside the project"
}

test_second_init_changes_nothing() {
  bash "$BIN" init >/dev/null 2>&1
  echo "project notes" >> DEVELOPMENT.md
  bash "$BIN" init > out.txt 2>&1 || fail "second init failed: $(cat out.txt)" || return 1
  [[ "$(tail -1 DEVELOPMENT.md)" == "project notes" ]] || fail "DEVELOPMENT.md was changed"
}

test_removed_commands_fail_with_an_explanation() {
  if bash "$BIN" sync-all > out.txt 2>&1; then
    fail "sync-all succeeded"
    return 1
  fi
  grep -q "removed in 2.0.0" out.txt || fail "no explanation: $(cat out.txt)"
}

for test_name in $(compgen -A function test_); do
  if (setup "$test_name" && "$test_name"); then
    echo "ok   $test_name"
  else
    echo "FAIL $test_name"
    failures=$((failures + 1))
  fi
done

echo
if (( failures > 0 )); then
  echo "$failures test(s) failed"
  exit 1
fi
echo "all tests passed"
