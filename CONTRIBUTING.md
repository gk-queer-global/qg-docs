# Contributing

Welcome! Thanks for your interest in contributing to EBWiki.  This guide contains the details you need to know to begin 
contributing code to the project.

Please start with the Code of Conduct and then continue to the following documents.

  1. [Code of Conduct](CODE_OF_CONDUCT.md)
  1. [Developing Code](DEVELOPMENT.md)
  1. [Submitting a Pull Request](PULL_REQUESTS.md)

## Fix stale GitHub links

CI runs the `stale-github-links` workflow on every pull request, on pushes to `main` and every Monday. It fails when a GitHub link here points at a repository that was renamed or moved, and the job log shows the rewrite it wants.

To fix it locally:

1. Install fixred once, built against your system libcurl so it can verify TLS. On Debian or Ubuntu: `sudo apt-get install libcurl4-openssl-dev`, then `cargo install fixred --version 1.1.3 --locked`. If the script exits 3 with "could not verify TLS", reinstall fixred this way.
2. From the repository root, run `scripts/fix-stale-github-links.sh`. It rewrites moved GitHub links in tracked text files (Markdown, YAML, TOML, JSON, text and HTML) to their current address.
3. Review the diff and commit it.

Links to private, deleted or missing repositories are left alone. So are links that redirect by design, such as `releases/latest` and new-issue forms. To check without keeping changes, run `scripts/fix-stale-github-links.sh --check` and then `git checkout -- .`.

Tests: `scripts/test-fix-stale-github-links-offline.sh` (no network) and `scripts/test-fix-stale-github-links.sh` (live GitHub). The `stale-github-links-selftest` workflow runs both when the script or workflows change.
