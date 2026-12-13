#!/usr/bin/env bash
# Release gate — the single entry point for every repo check.
#
#   ./scripts/check.sh
#
# CI (.github/workflows/ci.yml) runs exactly this script, so a local pass means
# a CI pass. The shared steps come from scripts/lib/gate.sh (managed by
# repo-template); this repository's own steps render the template in each of
# its variants and run every rendered repository's gate (tests/render.sh), and
# check the Renovate presets with Renovate's own validator
# (scripts/validate-renovate.sh; in CI, .github/workflows/renovate.yml).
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

step "Renovate presets and renovate.json (scripts/validate-renovate.sh)"
if [[ -n "${CI:-}" ]] && ! command -v podman > /dev/null && ! command -v npx > /dev/null; then
  echo "SKIP: the job image has no validator; the Renovate workflow runs it in Renovate's image"
else
  scripts/validate-renovate.sh
fi

gate_secret_scan
gate_done
