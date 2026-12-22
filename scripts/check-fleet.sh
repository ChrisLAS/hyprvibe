#!/usr/bin/env bash
# Evaluate without activation. The full check needs the private Colony client.
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:-}" in
  "") hosts=(nixbook review-xps14 nixstation nixvader) ;;
  --public) hosts=(nixbook review-xps14) ;;
  *) echo "usage: $0 [--public]" >&2; exit 2 ;;
esac

for host in "${hosts[@]}"; do
  nix eval --no-write-lock-file ".#nixosConfigurations.$host.config.system.build.toplevel.drvPath"
done
python3 scripts/test-dms-profile-migration.py
python3 scripts/test-codex-staging.py

if [[ ${1:-} == --public ]]; then
  # These hosts import a private flake input. Still check their Nix syntax.
  for file in hosts/{nixstation,nixvader}/*.nix modules/colony-builder-client.nix; do
    nix-instantiate --parse "$file" >/dev/null
  done
else
  python3 scripts/test-activation-resilience.py
  nix eval --json --no-write-lock-file \
    .#nixosConfigurations.nixstation.config.services.colony-builder-client.stagePreflightCommand \
    | python3 -c 'import json, sys
if json.load(sys.stdin)[-2:] != ["--branch", "main"]:
    sys.exit("Nixstation boot staging must verify main")'
fi
