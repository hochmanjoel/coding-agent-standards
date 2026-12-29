#!/usr/bin/env bash
# Regression tests for agent-docs. Needs only bash and git.
#
# Usage: bash tests/test_agent_docs.sh
# Set AGENT_DOCS_BIN to test a different copy of the script.

set -uo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BIN="${AGENT_DOCS_BIN:-$REPO_DIR/agent-docs}"
REAL_GIT="$(command -v git)"
TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

failures=0

fail() { echo "    $*"; return 1; }

template_version() { sed -nE '1s/.*"version": "([^"]*)".*/\1/p' "$1"; }

set_template_version() {
  local file="$1" version="$2"
  sed -E "1s/\"version\": \"[^\"]*\"/\"version\": \"$version\"/" "$file" > "$file.new"
  mv "$file.new" "$file"
}

# Isolated HOME, an upstream repo, a clone of it as the source, and three
# registered projects whose paths contain spaces.
setup() {
  local name="$1"
  WORK="$TMP_ROOT/$name"
  export HOME="$WORK/home"
  export AGENT_DOCS_SOURCE="$WORK/source"
  export GIT_CONFIG_NOSYSTEM=1
  mkdir -p "$HOME" "$WORK/upstream"
  git config --global user.name Test
  git config --global user.email test@example.com
  git config --global commit.gpgsign false

  cp -R "$REPO_DIR/templates" "$REPO_DIR/CHANGES.md" "$WORK/upstream/"
  set_template_version "$WORK/upstream/templates/AGENTS.md" 1.0.0
  git -C "$WORK/upstream" init --quiet
  git -C "$WORK/upstream" add .
  git -C "$WORK/upstream" commit --quiet -m "Initial"
  git clone --quiet "$WORK/upstream" "$AGENT_DOCS_SOURCE"

  local project
  for project in one two three; do
    mkdir -p "$WORK/project $project"
    (cd "$WORK/project $project" && bash "$BIN" init --no-pull >/dev/null)
  done
}

publish_upgrade() {
  set_template_version "$WORK/upstream/templates/AGENTS.md" 9.0.0
  git -C "$WORK/upstream" commit --quiet -am "Upgrade"
}

project_version() { template_version "$WORK/project $1/AGENTS.md"; }

test_status_pulls_new_templates_when_timeout_is_not_installed() {
  publish_upgrade
  # A PATH holding only what the script needs, so `timeout` is absent on every OS.
  local tool
  mkdir "$WORK/bin"
  for tool in awk basename bash cat git grep sed sleep; do
    ln -s "$(command -v "$tool")" "$WORK/bin/$tool"
  done
  (cd "$WORK/project one" && PATH="$WORK/bin" bash "$BIN" status) > "$WORK/out" 2>&1 \
    || fail "status failed: $(cat "$WORK/out")" || return 1
  [[ "$(template_version "$AGENT_DOCS_SOURCE/templates/AGENTS.md")" == 9.0.0 ]] \
    || fail "source was not updated: $(head -1 "$WORK/out")"
}

test_status_continues_when_fetch_hangs() {
  mkdir "$WORK/bin"
  cat > "$WORK/bin/git" <<EOF
#!/usr/bin/env bash
[[ "\$*" == *" fetch "* ]] && exec sleep 30
exec "$REAL_GIT" "\$@"
EOF
  chmod +x "$WORK/bin/git"
  local start=$SECONDS
  (cd "$WORK/project one" && PATH="$WORK/bin:$PATH" bash "$BIN" status) > "$WORK/out" 2>&1 \
    || fail "status failed: $(cat "$WORK/out")" || return 1
  (( SECONDS - start < 20 )) || fail "fetch was not timed out" || return 1
  grep -q "continuing with local copy" "$WORK/out" || fail "no offline notice"
}

test_no_pull_leaves_source_untouched() {
  publish_upgrade
  (cd "$WORK/project one" && bash "$BIN" status --no-pull) >/dev/null 2>&1
  [[ "$(template_version "$AGENT_DOCS_SOURCE/templates/AGENTS.md")" == 1.0.0 ]] \
    || fail "source was updated despite --no-pull"
}

test_sync_all_applies_each_answer_to_its_own_project() {
  set_template_version "$AGENT_DOCS_SOURCE/templates/AGENTS.md" 9.0.0
  printf 'y\nn\ny\n' | bash "$BIN" sync-all --no-pull > "$WORK/out" 2>&1
  local got
  got="$(project_version one) $(project_version two) $(project_version three)"
  [[ "$got" == "9.0.0 1.0.0 9.0.0" ]] || fail "expected yes/no/yes, got versions: $got"
}

test_status_all_exits_zero_on_success() {
  bash "$BIN" status-all --no-pull > "$WORK/out" 2>&1 || fail "exit code $?"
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
