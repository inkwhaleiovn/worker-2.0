#!/usr/bin/env bash
set -euo pipefail

case "$TEX_LIVE_YEAR" in
  2025|2026) ;;
  *) echo "Unsupported TeX Live year." >&2; exit 1 ;;
esac

preview_slot=${COMPILE_PREVIEW_SLOT:-}
if [[ -n "$preview_slot" && ! "$preview_slot" =~ ^[a-z0-9]([a-z0-9-]{0,53}[a-z0-9])?$ ]]; then
  echo "COMPILE_PREVIEW_SLOT must be 1–55 lowercase ASCII letters, digits, or hyphens and start and end with a letter or digit." >&2
  exit 1
fi

if [[ -z ${WORKER_ENV:-} ]]; then
  echo "Set the WORKER_ENV repository secret before starting a worker." >&2
  exit 1
fi

if [[ -z ${DOCKERHUB_USERNAME:-} ]]; then
  echo "Set the DOCKERHUB_USERNAME repository variable before starting a worker." >&2
  exit 1
fi

umask 077
work_dir="$RUNNER_TEMP/inkwhale-worker"
env_file="$work_dir/worker.env"
mkdir -p "$work_dir"
printf '%s\n' "$WORKER_ENV" > "$env_file"
trap 'rm -f "$env_file"' EXIT

registry="docker.io/$DOCKERHUB_USERNAME/inkwhale-builder"
worker_image="$registry:latest"
tex_image="$registry-texlive:$TEX_LIVE_YEAR-v1"
png_image=""

docker pull "$worker_image"
docker pull "$tex_image"
docker tag "$tex_image" "inkwhale/texlive:$TEX_LIVE_YEAR-1"

if [[ ${ENABLE_PNG:-} == true ]]; then
  png_image="$registry-png:v1"
  docker pull "$png_image"
fi

docker run --detach --init --name "$WORKER_NAME" \
  --user "$(id -u):$(id -g)" \
  --group-add "$(stat -c '%g' /var/run/docker.sock)" \
  --network host \
  --env-file "$env_file" \
  --env "TMPDIR=$work_dir" \
  --env "COMPILE_TEX_LIVE_VERSION=$TEX_LIVE_YEAR" \
  --env "COMPILE_PREVIEW_SLOT=$preview_slot" \
  --env "COMPILE_PNG_IMAGE=$png_image" \
  --mount "type=bind,src=$work_dir,dst=$work_dir" \
  --mount type=bind,src=/var/run/docker.sock,dst=/var/run/docker.sock \
  "$worker_image"

for ((attempt = 0; attempt < 60; attempt++)); do
  if [[ $(docker inspect -f '{{.State.Running}}' "$WORKER_NAME") != true ]]; then
    echo "The worker exited before registering." >&2
    exit 1
  fi
  logs=$(docker logs "$WORKER_NAME" 2>&1)
  if grep -q 'Compile worker connected' <<<"$logs"; then
    echo "TeX Live $TEX_LIVE_YEAR worker registered."
    exit 0
  fi
  sleep 2
done

echo "The worker did not register within two minutes. Check backend and RabbitMQ connectivity." >&2
exit 1
