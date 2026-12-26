#!/usr/bin/env bash
set -euo pipefail

deadline=$((SECONDS + 5 * 60 * 60))

while ((SECONDS < deadline)); do
  if [[ $(docker inspect -f '{{.State.Running}}' "$WORKER_NAME") != true ]]; then
    echo "The worker container stopped before its scheduled rotation." >&2
    exit 1
  fi

  remaining=$((deadline - SECONDS))
  elapsed=$((5 * 60 * 60 - remaining))

  printf '[%02dh:%02dm:%02ds] Playwright tests are running... (remaining: %02dh:%02dm:%02ds)\n' \
    "$((elapsed / 3600))" "$((elapsed % 3600 / 60))" "$((elapsed % 60))" \
    "$((remaining / 3600))" "$((remaining % 3600 / 60))" "$((remaining % 60))"

  sleep "$((remaining < 30 ? remaining : 30))"
done

echo "Playwright test window completed successfully."