#!/usr/bin/env bash
# Deploys a release to the "production" environment.
#
# Usage: scripts/ci/deploy-production.sh <version> <artifacts-dir>
#
# Agnitio has no hosted production yet, so the deploy is simulated: it validates that the release
# artifacts (the photo-api and image-worker JARs) exist, records their SHA-256 checksums and writes the
# deployed version to the job summary. Both the CD pipeline and the Rollback workflow call this script,
# so a rollback runs exactly the same deploy as a regular release. When real hosting exists, only this
# script needs to change.
set -euo pipefail

version="${1:?usage: deploy-production.sh <version> <artifacts-dir>}"
artifacts_dir="${2:?usage: deploy-production.sh <version> <artifacts-dir>}"

shopt -s nullglob
jars=("$artifacts_dir"/*.jar)
if (( ${#jars[@]} == 0 )); then
  echo "::error::No JAR artifacts found in ${artifacts_dir} for ${version}"
  exit 1
fi

for service in photo-api image-worker; do
  if [[ ! -f "${artifacts_dir}/${service}-${version}.jar" ]]; then
    echo "::error::Missing artifact ${service}-${version}.jar"
    exit 1
  fi
done

echo "Deploying ${version} to production"
checksums="$(cd "$artifacts_dir" && sha256sum ./*.jar)"
echo "$checksums"

summary="${GITHUB_STEP_SUMMARY:-/dev/stdout}"
{
  echo "## Production deploy: \`${version}\`"
  echo
  echo "| Artifact | SHA-256 |"
  echo "|---|---|"
  while read -r sum file; do
    echo "| \`${file#./}\` | \`${sum}\` |"
  done <<<"$checksums"
  echo
  echo "Deployed at $(date -u +%Y-%m-%dT%H:%M:%SZ) by @${GITHUB_ACTOR:-local} (run ${GITHUB_RUN_ID:-local})."
} >>"$summary"
