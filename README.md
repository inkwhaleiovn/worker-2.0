# InkWhale 2.0 compile worker

This repository runs a compile worker on a GitHub-hosted Linux runner. Each
run pulls the latest worker and the selected TeX Live toolchain from
[inkwhale-builder](https://github.com/inkwhalelabs/inkwhale-builder), starts
one container, and waits for it to register with the backend.

## Configure the repository

1. In **Settings → Secrets and variables → Actions**, set the repository
   variable `DOCKERHUB_USERNAME` to the Docker Hub account that publishes the
   images. For private images, also create the secret `DOCKERHUB_TOKEN` with
   read-only access.
2. In **Settings → Secrets and variables → Actions**, create a repository
   secret named `WORKER_ENV` using [worker.env.example](worker.env.example).
   Use the worker credentials and virtual host for the target backend.
   The workflow inputs set `COMPILE_TEX_LIVE_VERSION` and
   `COMPILE_PREVIEW_SLOT`.
3. For backend or broker endpoints accessible only through Tailscale, set
   repository variable `TAILSCALE_ENABLED=true` and secrets
   `TS_OAUTH_CLIENT_ID` and `TS_OAUTH_SECRET`. The runner joins as an
   ephemeral node with `tag:ci`, overridable through `TAILSCALE_TAGS`.
   The OAuth client and tailnet policy must allow that tag to reach the
   intended services. Use HTTPS for a backend outside the runner's loopback.
4. For optional PNG optimization, set repository variable `ENABLE_PNG=true`
   and enable `COMPILE_PNG_CACHE=1` on the backend.

## Start and rotate

Open **Actions → Run InkWhale 2.0 worker → Run workflow** on `main` and
choose 2025 or 2026. Optionally enter a unique preview slot such as
`runner-2026`. Leave it blank to disable live PDF preview.

For live preview, set `COMPILE_PREVIEW_EDITOR_ORIGIN` in `WORKER_ENV` and
add the Cloudflare remotely managed tunnel token as the repository secret
`CLOUDFLARE_TUNNEL_TOKEN`. The workflow starts a `cloudflared` container on
the same runner as the worker. In Cloudflare, set the published hostname
for the slot, for example `preview-runner-2026.inkwhale.io.vn`, to forward
`/compile-preview/` requests to `http://127.0.0.1:43127`.

One token is used across rotations of the same tunnel. Run only one active
preview connector for that tunnel when its origin is the local worker, since
Cloudflare can send requests to any active connector for the tunnel.

A normal run registers, stays online for five hours, then queues another
run with the same year and preview slot. The next runner starts after
the previous one finishes cleanup and pulls the images again. There is a
short gap while GitHub allocates the runner and the images are pulled.

Concurrency permits one active run per named slot, or one per year when
the slot is blank. A failed or cancelled run
does not enqueue a replacement. For a single test run, set repository
variable `WORKER_AUTO_RESTART=false` before dispatching it. To stop an
ongoing chain, set the variable and cancel any active and queued runs.

GitHub-hosted runner usage includes the time the worker waits for jobs.
Each five-hour cycle per year uses about 300 runner minutes plus setup.
