#!/bin/bash
# usage: ci/bump.sh <submodule> [<release tag regex>]
#
# Moves <submodule> to its newest release tag matching the regex, or with no
# regex to the head of its branch (.gitmodules branch, else the remote HEAD),
# and stages the new commit in the superproject. The last line printed is a
# one-line summary ("<submodule>: <old> -> <new>" when it moved).
#
# Never moves backwards: a branch head must contain the current commit, and a
# release must be newer (by version sort) than the release the submodule is
# on, or contain the current commit if it isn't on a release. Releases can be
# tagged on release branches (lwip, wolfssl), so a newer release needn't
# contain the current one.
set -eo pipefail

sub=$1
tags=$2
top=$(git rev-parse --show-toplevel)
cd "$top"

# The large upstream submodules are normally shallow; this needs their history
git submodule -q update --init --no-recommend-shallow -- "$sub"
if [ "$(git -C "$sub" rev-parse --is-shallow-repository)" = true ]; then
  git -C "$sub" fetch -q --unshallow --tags origin
fi
if ! git -C "$sub" diff --quiet HEAD; then
  echo "$sub: has local changes (a build patches some submodules in place); run make reset.<component> first"
  exit 1
fi
branch=$(git config -f .gitmodules "submodule.$sub.branch" || echo HEAD)

cd "$sub"
cur=$(git rev-parse HEAD)

if [ -n "$tags" ]; then
  name() { git describe --tags --always "$1"; }
  new=$(git ls-remote --tags --refs origin | sed 's|.*refs/tags/||' | grep -E "$tags" | sort -V | tail -n1)
  if [ -z "$new" ]; then
    echo "$sub: no release tags match $tags"
    exit 1
  fi
  git fetch -q origin tag "$new"
  on=$(git tag --points-at "$cur" | grep -E "$tags" | sort -V | tail -n1 || true)
  newer=
  if [ -n "$on" ]; then
    if [ "$on" != "$new" ] && [ "$(printf '%s\n' "$on" "$new" | sort -V | tail -n1)" = "$new" ]; then
      newer=yes
    fi
  elif git merge-base --is-ancestor "$cur" "$new" && ! git merge-base --is-ancestor "$new" "$cur"; then
    newer=yes
  fi
  if [ -z "$newer" ]; then
    echo "$sub: up to date ($(name "$cur"); newest release $new)"
    exit 0
  fi
else
  name() { git log -1 --format='%h (%cs)' "$1"; }
  git fetch -q origin "$branch"
  new=$(git rev-parse FETCH_HEAD)
  if git merge-base --is-ancestor "$new" "$cur"; then
    echo "$sub: up to date ($(name "$cur"))"
    exit 0
  elif ! git merge-base --is-ancestor "$cur" "$new"; then
    echo "$sub: $branch ($(name "$new")) does not contain the current commit $(name "$cur"); not moving"
    exit 0
  fi
fi

git checkout -q --detach "$new"
git -C "$top" add "$sub"
echo "$sub: $(name "$cur") -> $(name HEAD)"
