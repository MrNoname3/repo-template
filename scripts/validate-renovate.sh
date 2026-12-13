#!/usr/bin/env bash
# Runs Renovate's validator over renovate.json and the presets in renovate/.
# It uses renovate-config-validator where installed (the Renovate workflow
# runs in Renovate's image), else the npm package through npx, else Renovate's
# image through podman, all at the version below.
set -euo pipefail
cd "$(dirname "$0")/.."

# renovate: datasource=docker depName=docker.io/renovate/renovate
RENOVATE_VERSION=45.28.2

validate=(renovate-config-validator --strict --no-global renovate.json renovate/*.json)
if command -v renovate-config-validator > /dev/null; then
  "${validate[@]}"
elif command -v npx > /dev/null; then
  npx --yes --package "renovate@${RENOVATE_VERSION}" -- "${validate[@]}"
elif command -v podman > /dev/null; then
  podman run --rm -v "${PWD}:/repo:ro,z" -w /repo --entrypoint "${validate[0]}" \
    "docker.io/renovate/renovate:${RENOVATE_VERSION}" "${validate[@]:1}"
else
  echo "FAIL: none of renovate-config-validator, npx or podman is installed" >&2
  exit 1
fi
