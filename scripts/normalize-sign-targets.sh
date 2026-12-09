#!/bin/sh
# Turn a hand-written image list on stdin into signing targets on stdout.
#
# Usage: normalize-sign-targets.sh < list.txt
#
# Each line is an image reference. Blank lines, '#' comments and duplicates are
# dropped. A reference without a registry (e.g. rancher/rancher:v2.15.4) expands
# to both Prime registries. A reference that names a Prime registry is kept
# as-is. Anything else (DockerHub, ...) is an error: only Prime is signed.

set -eu

export LC_ALL=C

tmp=$(mktemp "${TMPDIR:-/tmp}/normalize-sign-targets.XXXXXX")
trap 'rm -f "$tmp"' EXIT

# Not piped into sort, so a failing awk (non-Prime reference) fails the script.
awk '
  { sub(/#.*/, ""); gsub(/[ \t\r]/, "") }
  $0 == "" { next }
  /^(registry|stgregistry)\.suse\.com\// { print; next }
  /^[a-z0-9.-]+(:[0-9]+)?\// && $0 ~ /^[^\/]*[.:][^\/]*\// {
    print "error: not a Prime registry reference: " $0 > "/dev/stderr"
    bad = 1
    next
  }
  { print "registry.suse.com/" $0; print "stgregistry.suse.com/" $0 }
  END { exit bad }
' > "$tmp"

sort -u "$tmp"
