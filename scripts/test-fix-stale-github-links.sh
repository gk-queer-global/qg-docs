#!/usr/bin/env bash
# Self-test for scripts/fix-stale-github-links.sh against live GitHub (GKT-2198,
# acceptance criterion 1). Builds a throwaway git repository of fixture files,
# runs the script in --check and fix modes, and compares each file with what it
# should become. Needs network access and fixred on PATH.
set -euo pipefail

script="$(cd "$(dirname "$0")" && pwd)/fix-stale-github-links.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"
git init -q
git config user.email selftest@example.invalid
git config user.name selftest

failures=0
pass() { echo "ok - $1"; }
fail() { echo "not ok - $1"; failures=$((failures + 1)); }

# fixture name, content, expected content after the fix
add_fixture() {
  printf '%s\n' "$2" > "$1"
  printf '%s\n' "$3" > "$1.expected"
}

# A repository that moved: rewritten to its new owner.
add_fixture moved.md \
  'See https://github.com/grand-kru-technologies/hub-framework for the hub.' \
  'See https://github.com/gk-queer-global/hub-framework for the hub.'
# A current repository: unchanged.
add_fixture current.md \
  'Docs live at https://github.com/gk-queer-global/qg-docs today.' \
  'Docs live at https://github.com/gk-queer-global/qg-docs today.'
# A repository that does not exist (404, or 403 behind some proxies): unchanged.
add_fixture gone.md \
  'Old link https://github.com/gk-queer-global/does-not-exist-gkt-2198 here.' \
  'Old link https://github.com/gk-queer-global/does-not-exist-gkt-2198 here.'
# A "latest release" link redirects by design: unchanged.
add_fixture latest.md \
  'Get it from https://github.com/rhysd/fixred/releases/latest now.' \
  'Get it from https://github.com/rhysd/fixred/releases/latest now.'
# A new-issue form redirects to sign-in: unchanged.
add_fixture new-issue.md \
  'Report bugs at https://github.com/rhysd/fixred/issues/new please.' \
  'Report bugs at https://github.com/rhysd/fixred/issues/new please.'
# A non-GitHub link that redirects: out of scope, unchanged.
add_fixture other-host.md \
  'Go docs: https://golang.org/doc/ for reference.' \
  'Go docs: https://golang.org/doc/ for reference.'
# A file type the script does not read: unchanged even though it is stale.
add_fixture script.sh \
  'echo https://github.com/grand-kru-technologies/hub-framework' \
  'echo https://github.com/grand-kru-technologies/hub-framework'

git add -- *.md script.sh
git commit -q -m fixtures

set +e
check_output="$("$script" --check 2>&1)"
check_status=$?
set -e
echo "$check_output"
if [ "$check_status" -eq 1 ]; then pass "--check exits 1 when a link moved"; else fail "--check exited $check_status, expected 1"; fi
if grep -q '^+See https://github.com/gk-queer-global/hub-framework' <<<"$check_output"; then
  pass "--check prints the rewrite diff"
else
  fail "--check output lacks the rewrite diff"
fi

for f in moved.md current.md gone.md latest.md new-issue.md other-host.md script.sh; do
  if cmp -s "$f" "$f.expected"; then pass "$f is as expected"; else fail "$f differs:"; diff "$f.expected" "$f" || true; fi
done

git commit -q -am "apply fix"
if "$script" --check >/dev/null 2>&1; then pass "--check exits 0 once links are current"; else fail "--check still fails after the fix"; fi

if "$script" --bogus >/dev/null 2>&1; then fail "unknown option accepted"; else pass "unknown option is refused"; fi

echo "failures: $failures"
[ "$failures" -eq 0 ]
