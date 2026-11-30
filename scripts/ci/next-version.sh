#!/usr/bin/env bash
# Computes the next semantic version from the Conventional Commits merged since the last release tag.
#
# Usage: scripts/ci/next-version.sh [<commit-sha>]   (defaults to HEAD)
#
# Prints, one per line (ready to be appended to $GITHUB_OUTPUT):
#   previous=<last tag, or empty>
#   bump=<major|minor|patch|none>
#   release=<true|false>
#   version=<vX.Y.Z, or empty when release=false>
#
# Rules:
#   - "type!:" or "BREAKING CHANGE" -> major
#   - "feat:"                       -> minor
#   - "fix:"                        -> patch
#   - anything else (docs, chore, test, refactor, ci...) -> no release
#   - the first release of the repository is always v1.0.0
set -euo pipefail

target="${1:-HEAD}"
initial_version="1.0.0"

previous="$(git describe --tags --abbrev=0 --match 'v[0-9]*.[0-9]*.[0-9]*' "$target" 2>/dev/null || true)"

if [[ -n "$previous" ]]; then
  range="${previous}..${target}"
else
  range="$target"
fi

# Subjects and bodies: merge commits ("Merge pull request #N") keep the PR title in the body,
# and squash merges keep it in the subject. Both are inspected.
messages="$(git log --format='%s%n%b' "$range")"

type_prefix='^[[:space:]]*[a-z]+(\([^)]*\))?'
if grep -Eq "${type_prefix}!:|BREAKING CHANGE" <<<"$messages"; then
  bump="major"
elif grep -Eq '^[[:space:]]*feat(\([^)]*\))?:' <<<"$messages"; then
  bump="minor"
elif grep -Eq '^[[:space:]]*fix(\([^)]*\))?:' <<<"$messages"; then
  bump="patch"
else
  bump="none"
fi

version=""
if [[ "$bump" != "none" ]]; then
  if [[ -z "$previous" ]]; then
    version="v${initial_version}"
  else
    IFS='.' read -r major minor patch <<<"${previous#v}"
    case "$bump" in
      major) major=$((major + 1)); minor=0; patch=0 ;;
      minor) minor=$((minor + 1)); patch=0 ;;
      patch) patch=$((patch + 1)) ;;
    esac
    version="v${major}.${minor}.${patch}"
  fi
fi

echo "previous=${previous}"
echo "bump=${bump}"
echo "release=$([[ -n "$version" ]] && echo true || echo false)"
echo "version=${version}"
