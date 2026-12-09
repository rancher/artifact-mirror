#!/bin/sh
# Print the mirror targets from regsync.yaml that need signing, one per line.
# Only the Rancher Prime registries (registry.suse.com and stgregistry.suse.com)
# are signed; images on other registries such as DockerHub are never listed.
#
# Usage: find-sign-targets.sh [BEFORE_SHA]
#
# With no argument (or an all-zero SHA), prints every target. With a commit,
# prints only the targets added to regsync.yaml since that commit. If that
# commit can't be fetched or has no regsync.yaml, warns and prints every
# target; signing skips images that are already signed, so this is safe.
#
# Requires: git, yq (mikefarah).

set -eu

export LC_ALL=C

BEFORE="${1:-}"
REGSYNC_FILE="regsync.yaml"

cd "$(git rev-parse --show-toplevel)"

# BSD mktemp ignores $TMPDIR unless given a template.
tmp=$(mktemp -d "${TMPDIR:-/tmp}/find-sign-targets.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

list_targets() {
  yq '.sync[].target' | { grep -E '^(registry|stgregistry)\.suse\.com/' || true; } | sort -u
}

list_targets < "$REGSYNC_FILE" > "$tmp/all"

# An empty argument or a SHA made only of zeros (the "before" of a new branch)
# means there is nothing to compare against.
if [ -z "$(printf '%s' "$BEFORE" | tr -d '0')" ]; then
  cat "$tmp/all"
  exit 0
fi

if ! git cat-file -e "${BEFORE}^{commit}" 2>/dev/null &&
  ! git fetch --no-tags --depth=1 origin "$BEFORE" >&2; then
  echo "warning: cannot fetch ${BEFORE}; using all targets" >&2
  cat "$tmp/all"
  exit 0
fi

if ! git show "${BEFORE}:${REGSYNC_FILE}" > "$tmp/old.yaml" 2>/dev/null; then
  echo "warning: no ${REGSYNC_FILE} at ${BEFORE}; using all targets" >&2
  cat "$tmp/all"
  exit 0
fi

list_targets < "$tmp/old.yaml" > "$tmp/old"
comm -13 "$tmp/old" "$tmp/all"
