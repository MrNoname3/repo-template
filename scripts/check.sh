#!/usr/bin/env bash
# Release gate — the single entry point for every repo check.
#
#   ./scripts/check.sh
#
# CI (.github/workflows/ci.yml) runs exactly this script, so a local pass means
# a CI pass. The shared steps come from scripts/lib/gate.sh (managed by
# repo-template); this repository's own steps render the template in each of
# its variants, run every rendered repository's gate (tests/render.sh) and
# hold the managed shell scripts to shellcheck's style checks.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=lib/gate.sh
. scripts/lib/gate.sh

gate_toolchain
gate_shellcheck

step "forge.toml (scripts/sync.py, no token: the file only)"
env -u SYNC_TOKEN "$VENV/bin/python" scripts/sync.py

step "workflow templates are YAML before rendering (Renovate reads them so)"
"$VENV/bin/python" -c 'import sys, yaml; [yaml.safe_load(open(f)) for f in sys.argv[1:]]' \
  template/.github/workflows/*.jinja
echo "OK"

step "template variants (tests/render.sh)"
tests/render.sh

# The shell the template manages also passes shellcheck's style checks, so a
# repository may hold its own scripts to them without exempting these.
step "managed shell in shellcheck's style, every variant"
"$VENV/bin/shellcheck" \
  --enable=require-variable-braces,require-double-brackets,quote-safe-variables,add-default-case \
  work/render/*/scripts/ensure-venv.sh work/render/*/scripts/lib/gate.sh
echo "OK"

gate_secret_scan
gate_done
