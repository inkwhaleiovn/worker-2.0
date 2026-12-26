#!/usr/bin/env bash
set -euo pipefail

if [[ -z ${CLOUDFLARE_TUNNEL_TOKEN:-} ]]; then
  echo "Set the CLOUDFLARE_TUNNEL_TOKEN repository secret to enable live preview." >&2
  exit 1
fi

umask 077
token_file=$(mktemp "$RUNNER_TEMP/cloudflare-preview.XXXXXX")
trap 'rm -f "$token_file"' EXIT
printf '%s\n' "$CLOUDFLARE_TUNNEL_TOKEN" > "$token_file"

tunnel_name="$WORKER_NAME-tunnel"
docker run --detach --pull always --name "$tunnel_name" \
  --user "$(id -u):$(id -g)" \
  --network host \
  --mount "type=bind,src=$token_file,dst=/run/cloudflare-tunnel-token,readonly" \
  cloudflare/cloudflared:latest tunnel --no-autoupdate run --token-file /run/cloudflare-tunnel-token

for ((attempt = 0; attempt < 30; attempt++)); do
  if [[ $(docker inspect -f '{{.State.Running}}' "$tunnel_name") != true ]]; then
    echo "Cloudflare Tunnel exited before connecting." >&2
    exit 1
  fi
  logs=$(docker logs "$tunnel_name" 2>&1)
  if grep -q 'Registered tunnel connection' <<<"$logs"; then
    echo "Cloudflare preview tunnel connected."
    exit 0
  fi
  sleep 2
done

echo "Cloudflare Tunnel did not connect within one minute." >&2
exit 1
