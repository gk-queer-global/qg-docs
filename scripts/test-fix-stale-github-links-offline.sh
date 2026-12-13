#!/usr/bin/env bash
# Offline unit test for scripts/fix-stale-github-links.sh (GKT-2198). Puts a stub
# fixred on PATH that records its arguments and rewrites one known moved link,
# then checks the script's file selection, filters, exit codes and messages.
# Needs no network.
set -euo pipefail

script="$(cd "$(dirname "$0")" && pwd)/fix-stale-github-links.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

failures=0
pass() { echo "ok - $1"; }
fail() { echo "not ok - $1"; failures=$((failures + 1)); }

mkdir -p "$work/bin"
cat > "$work/bin/fixred" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$FIXRED_ARGS_LOG"
if [ -n "${FIXRED_STUB_TLS_FAIL:-}" ]; then
  echo '[WARN ] Could not resolve "https://github.com/x/y": [60] SSL peer certificate or SSH remote key was not OK (SSL certificate problem: unable to get local issuer certificate)' >&2
  exit 0
fi
for arg in "$@"; do
  [ -f "$arg" ] && sed -i 's#github.com/old-owner/repo#github.com/new-owner/repo#g' "$arg"
done
exit 0
STUB
chmod +x "$work/bin/fixred"
export FIXRED_ARGS_LOG="$work/args.log"

new_repo() {
  rm -rf "$work/repo" && mkdir "$work/repo" && cd "$work/repo"
  git init -q && git config user.email t@example.invalid && git config user.name t
}

# 1. Empty repository: nothing to check, exit 0, fixred not called.
new_repo
rm -f "$FIXRED_ARGS_LOG"
if out="$(PATH="$work/bin:$PATH" "$script" --check)" && [ ! -f "$FIXRED_ARGS_LOG" ] && grep -q 'No tracked text files' <<<"$out"; then
  pass "empty repository exits 0 without calling fixred"
else
  fail "empty repository"
fi

# 2. Only tracked text files are passed, with the GitHub filters.
new_repo
printf 'https://github.com/old-owner/repo\n' > a.md
printf 'x: https://github.com/current/repo\n' > b.yml
printf 'echo hi\n' > c.sh
printf 'untracked https://github.com/old-owner/repo\n' > untracked.md
git add a.md b.yml c.sh && git commit -q -m init
set +e
out="$(PATH="$work/bin:$PATH" "$script" --check 2>&1)"; status=$?
set -e
args="$(cat "$FIXRED_ARGS_LOG")"
if grep -qx 'a.md' <<<"$args" && grep -qx 'b.yml' <<<"$args"; then pass "tracked .md and .yml files are passed"; else fail "tracked text files missing: $args"; fi
if ! grep -qx 'c.sh' <<<"$args" && ! grep -qx 'untracked.md' <<<"$args"; then pass "scripts and untracked files are skipped"; else fail "wrong files passed: $args"; fi
if grep -qx -- '--extract' <<<"$args" && grep -qxF '^https://github\.com/' <<<"$args"; then pass "only GitHub links are extracted"; else fail "extract filter missing: $args"; fi
if grep -qx -- '--ignore' <<<"$args" && grep -q 'releases/latest' <<<"$args"; then pass "redirect-by-design paths are ignored"; else fail "ignore filter missing: $args"; fi

# 3. --check exits 1 with the diff and the fix hint when a link moved.
if [ "$status" -eq 1 ]; then pass "--check exits 1 when a link moved"; else fail "--check exited $status"; fi
if grep -q '^+https://github.com/new-owner/repo' <<<"$out" && grep -q '::error::' <<<"$out"; then pass "--check prints the diff and an error"; else fail "--check output: $out"; fi

# 4. Fix mode rewrites in place and exits 0.
git checkout -q -- a.md
if PATH="$work/bin:$PATH" "$script" >/dev/null && grep -q 'new-owner' a.md; then pass "fix mode rewrites in place"; else fail "fix mode"; fi

# 5. --check passes once everything is current.
git commit -q -am fixed
if PATH="$work/bin:$PATH" "$script" --check >/dev/null; then pass "--check exits 0 when links are current"; else fail "--check after fix"; fi

# 6. Bad option exits 2; missing fixred exits 2 with an install hint.
set +e
PATH="$work/bin:$PATH" "$script" --bogus >/dev/null 2>&1; bogus=$?
out="$(PATH="/usr/bin:/bin" "$script" --check 2>&1)"; missing=$?
set -e
if [ "$bogus" -eq 2 ]; then pass "unknown option exits 2"; else fail "unknown option exited $bogus"; fi
if [ "$missing" -eq 2 ] && grep -q 'cargo install fixred' <<<"$out"; then pass "missing fixred exits 2 with an install hint"; else fail "missing fixred exited $missing"; fi

# 7. A TLS failure inside fixred fails the check (exit 3), never a silent pass.
set +e
out="$(FIXRED_STUB_TLS_FAIL=1 PATH="$work/bin:$PATH" "$script" --check 2>&1)"; tls=$?
set -e
if [ "$tls" -eq 3 ] && grep -q 'could not verify TLS' <<<"$out"; then pass "a TLS failure exits 3 instead of passing"; else fail "TLS failure exited $tls"; fi

echo "failures: $failures"
[ "$failures" -eq 0 ]
