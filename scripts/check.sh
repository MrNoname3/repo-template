#!/usr/bin/env bash
# Release gate — the single entry point for every repo check.
#
#   ./scripts/check.sh
#
# CI (.github/workflows/ci.yml) runs exactly this script, so a local pass means
# a CI pass. The shared steps come from scripts/lib/gate.sh (managed by
# repo-template); this repository's own steps render the template in each of
# its variants and run every rendered repository's gate (tests/render.sh), and
# check the Renovate presets with Renovate's own validator.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=lib/gate.sh
. scripts/lib/gate.sh

gate_toolchain
gate_shellcheck

step "forge.toml (scripts/sync.py, no token: the file only)"
env -u SYNC_TOKEN "${VENV}/bin/python" scripts/sync.py

step "workflow templates are YAML before rendering (Renovate reads them so)"
"${VENV}/bin/python" -c 'import sys, yaml; [yaml.safe_load(open(f)) for f in sys.argv[1:]]' \
  template/.github/workflows/*.jinja
echo "OK"

step "template variants (tests/render.sh)"
tests/render.sh

# The validator comes from npm when npx is installed, otherwise from Renovate's
# image through podman; both at this version.
# renovate: datasource=docker depName=docker.io/renovate/renovate
RENOVATE_VERSION=45.28.2
step "Renovate presets and renovate.json (renovate-config-validator ${RENOVATE_VERSION})"
validate=(renovate-config-validator --strict --no-global renovate.json renovate/*.json)
if command -v npx > /dev/null; then
  npx --yes --package "renovate@${RENOVATE_VERSION}" -- "${validate[@]}"
elif command -v podman > /dev/null; then
  podman run --rm -v "${PWD}:/repo:ro,z" -w /repo --entrypoint "${validate[0]}" \
    "docker.io/renovate/renovate:${RENOVATE_VERSION}" "${validate[@]:1}"
else
  echo "FAIL: neither npx nor podman is installed" >&2
  exit 1
fi

gate_secret_scan
gate_done
