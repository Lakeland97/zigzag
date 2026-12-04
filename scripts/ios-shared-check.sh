#!/bin/zsh
# Guards the iOS shared-file surface. A mainline cross-patch runs this after touching Zigzag/ or project.yml.
#
# It checks three things:
#   1. every `Zigzag/...` path in project.yml exists on disk;
#   2. the number of shared paths matches the marker in docs/ios-port/SHARED.md;
#   3. every shared path is named in that document, and the one recorded Mac edit is still guarded.
set -euo pipefail
cd "$(dirname "$0")/.."

project=project.yml
doc=docs/ios-port/SHARED.md

if [[ ! -f "$project" ]]; then
  print -u2 "ios-shared-check: $project not found"
  exit 1
fi
if [[ ! -f "$doc" ]]; then
  print -u2 "ios-shared-check: $doc not found"
  exit 1
fi

typeset -a paths
paths=(${(f)"$(grep -E '^[[:space:]]*- path: Zigzag/' "$project" | sed -E 's/^[[:space:]]*- path:[[:space:]]*//')"})

if (( ${#paths[@]} == 0 )); then
  print -u2 "ios-shared-check: no shared Zigzag/ paths found in $project"
  exit 1
fi

failed=0

# 1. Every listed file must exist. Name the missing path.
for p in "${paths[@]}"; do
  if [[ ! -f "$p" ]]; then
    print -u2 "ios-shared-check: missing shared path: $p"
    failed=1
  fi
done

# 2. The documented count must match the target.
documented=$(sed -nE 's/.*<!-- ios-shared-adopted: ([0-9]+) -->.*/\1/p' "$doc" | head -1)
if [[ -z "$documented" ]]; then
  print -u2 "ios-shared-check: $doc has no '<!-- ios-shared-adopted: N -->' marker"
  failed=1
elif (( ${#paths[@]} != documented )); then
  print -u2 "ios-shared-check: $project lists ${#paths[@]} shared paths, $doc documents $documented"
  failed=1
fi

# 3. Every path must appear in the document by its exact project.yml path.
for p in "${paths[@]}"; do
  if ! grep -Fq "\`$p\`" "$doc"; then
    print -u2 "ios-shared-check: shared path is not documented in $doc: $p"
    failed=1
  fi
done

# 4. The one recorded Mac edit: the first three lines of PageFind must still be the guard.
pagefind=Zigzag/Web/PageFind.swift
if [[ -f "$pagefind" ]]; then
  first=$(sed -n '1p' "$pagefind")
  second=$(sed -n '2p' "$pagefind")
  third=$(sed -n '3p' "$pagefind")
  if [[ "$first" != '#if canImport(AppKit)' || "$second" != 'import AppKit' || "$third" != '#endif' ]]; then
    print -u2 "ios-shared-check: the recorded PageFind guard is gone or has moved from $pagefind:1"
    failed=1
  fi
else
  print -u2 "ios-shared-check: missing shared path: $pagefind"
  failed=1
fi

if (( failed != 0 )); then
  exit 1
fi

print "ios-shared-check: ${#paths[@]} shared paths present and documented"
