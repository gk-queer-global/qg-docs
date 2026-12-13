#!/usr/bin/env bash
# Rewrites GitHub links whose repository was renamed or moved, so they point at
# the repository's current address. Uses fixred (https://github.com/rhysd/fixred,
# MIT), which follows HTTP redirects and leaves broken or private links alone.
#
# Usage:
#   scripts/fix-stale-github-links.sh           rewrite stale links in place
#   scripts/fix-stale-github-links.sh --check   rewrite, then exit 1 if anything changed
#
# Needs fixred 1.1.3 on PATH, built against the system libcurl so it can verify
# TLS (Debian or Ubuntu: apt-get install libcurl4-openssl-dev first), then:
#   cargo install fixred --version 1.1.3 --locked
# Exit codes: 0 links current (or fixed), 1 a link moved (--check), 2 usage or
# missing fixred, 3 fixred could not verify TLS, so nothing was checked.
# GKT-2198.
set -euo pipefail

# Only GitHub links are touched.
readonly EXTRACT='^https://github\.com/'
# GitHub paths that redirect by design, not because a repository moved:
# "latest" release links, new issue or PR forms, compare and archive links,
# sign-in pages and raw file links. Rewriting those would pin or break them.
readonly IGNORE='/(releases/latest|issues/new|pull/new|compare/|archive/|raw/|login|join|signup|sponsors/)|[?&]raw=|github\.com/(login|join|signup|settings|notifications|new)([/?#]|$)'
# Text files that can hold links.
readonly PATTERNS=('*.md' '*.mdx' '*.markdown' '*.yml' '*.yaml' '*.toml' '*.json' '*.txt' '*.html')

mode="${1:-fix}"
case "$mode" in
  fix|--check) ;;
  *) echo "usage: $0 [--check]" >&2; exit 2 ;;
esac

if ! command -v fixred >/dev/null 2>&1; then
  echo "fixred not found; install it with: cargo install fixred --version 1.1.3 --locked" >&2
  exit 2
fi

files=()
while IFS= read -r -d '' file; do
  files+=("$file")
done < <(git ls-files -z -- "${PATTERNS[@]}")

if [ "${#files[@]}" -eq 0 ]; then
  echo "No tracked text files to check."
  exit 0
fi

echo "Checking GitHub links in ${#files[@]} file(s)."
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
fixred --verbose --extract "$EXTRACT" --ignore "$IGNORE" "${files[@]}" 2>&1 | tee "$log"

# fixred skips links it cannot fetch and still exits 0. A TLS failure means it
# fetched nothing, so a pass would be false. Fail loudly instead.
if grep -qE 'SSL (certificate problem|peer certificate)' "$log"; then
  echo "::error::fixred could not verify TLS certificates, so no link was checked. Build fixred against the system libcurl (install libcurl4-openssl-dev, then reinstall fixred)."
  exit 3
fi

if [ "$mode" = "--check" ]; then
  if ! git diff --exit-code -- "${files[@]}"; then
    echo "::error::Some GitHub links point at a renamed or moved repository (diff above). Run scripts/fix-stale-github-links.sh locally and commit the result."
    exit 1
  fi
  echo "All GitHub links point at current repository addresses."
fi
