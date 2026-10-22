#!/usr/bin/env bash
# Guards a release tag (docs/GIT-STRATEGY.md): the name is vX.Y.Z or vX.Y.Z-rc.N, config/version in project.godot at the tagged
# commit is X.Y.Z, and that commit is on origin/release/X.Y. .github/workflows/release.yml runs it before it builds anything.
# Usage: tools/check_release_tag.sh <tag> [<commit, default HEAD>]
# Needs the remote branches (a full clone, or git fetch origin 'refs/heads/release/*:refs/remotes/origin/release/*').
set -euo pipefail
cd "$(dirname "$0")/.."
tag="${1:?usage: tools/check_release_tag.sh <tag> [<commit>]}"
commit="${2:-HEAD}"

fail() { echo "RELEASE TAG FAIL: $*" >&2; exit 1; }

[[ "$tag" =~ ^v([0-9]+)\.([0-9]+)\.([0-9]+)(-rc\.[0-9]+)?$ ]] || fail "'$tag' is not vX.Y.Z or vX.Y.Z-rc.N"
major="${BASH_REMATCH[1]}" minor="${BASH_REMATCH[2]}" patch="${BASH_REMATCH[3]}"

version="$(git show "$commit:project.godot" | sed -n 's/^config\/version="\(.*\)"$/\1/p')"
[ "$version" = "$major.$minor.$patch" ] || fail "$tag needs config/version $major.$minor.$patch in project.godot, the commit has '$version' (set it on release/$major.$minor in the release PR, then tag)"

branch="origin/release/$major.$minor"
git rev-parse --verify --quiet "refs/remotes/$branch" >/dev/null || fail "there is no $branch: cut it from main first (docs/GIT-STRATEGY.md)"
[ -n "$(git branch -r --contains "$commit" --list "$branch")" ] || fail "the commit is not on $branch: a release is tagged on its release branch, never on main or a feature branch"

echo "release tag ok: $tag is version $version, on $branch"
