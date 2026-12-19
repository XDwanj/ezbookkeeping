#!/usr/bin/env bash
set -euo pipefail

# The parameters let local tests use two disposable repositories.
upstream_url="${1:-https://github.com/mayswind/ezbookkeeping.git}"
branch=main

# Git requires committer identity even when merge is invoked with --no-commit.
git_as_bot() {
  git -c core.hooksPath=/dev/null -c user.name='github-actions[bot]' \
    -c user.email='41898282+github-actions[bot]@users.noreply.github.com' "$@"
}
git fetch --no-tags "$upstream_url" "refs/heads/$branch"
upstream="$(git rev-parse FETCH_HEAD)"

if git merge-base --is-ancestor "$upstream" HEAD; then
  echo "Upstream is already included."
  echo "changed=false" >> "$GITHUB_OUTPUT"
else
  if ! git_as_bot merge --no-ff --no-commit "$upstream"; then
    git merge --abort 2>/dev/null || true
    echo "::error::Upstream merge needs manual review. Nothing was pushed."
    exit 1
  fi
  # Do not let an automated upstream merge change Actions permissions or triggers.
  if ! git diff --cached --quiet -- .github/workflows .github/actions .github/fork; then
    git merge --abort
    echo "::error::Upstream changes protected CI files. Review and sync manually."
    exit 1
  fi
  if ! git apply --check --whitespace=error .github/fork/optimized-build.patch; then
    git merge --abort
    echo "::error::The fork build overlay needs updating. Nothing was pushed."
    exit 1
  fi
  git_as_bot commit -m "Merge upstream mayswind/ezbookkeeping main"
  # Fast-forward only. A concurrent update must not be overwritten.
  git push origin "HEAD:refs/heads/$branch"
  echo "changed=true" >> "$GITHUB_OUTPUT"
fi
echo "commit=$(git rev-parse HEAD)" >> "$GITHUB_OUTPUT"
