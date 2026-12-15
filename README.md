# helm-umami

A Helm chart for [Umami](https://umami.is), the self-hostable, privacy-focused
web analytics platform. Umami has no official chart; this one deploys the
upstream image (`docker.umami.is/umami-software/umami`) unmodified.

Deliberately small: a Deployment, a Service, and an optional Gateway API
HTTPRoute. The database is out of scope — bring a PostgreSQL instance
(Umami v3 supports PostgreSQL only) and hand the chart its connection
string via a pre-existing Secret.

## Quickstart

```sh
kubectl create namespace umami
kubectl -n umami create secret generic umami-env \
  --from-literal=DATABASE_URL='postgresql://umami:<password>@<host>:5432/umami' \
  --from-literal=APP_SECRET="$(openssl rand -base64 32)"

helm install umami oci://ghcr.io/streetfortress/charts/helm-umami \
  --namespace umami --set fullnameOverride=umami
```

The chart is published to two registries from the same tag:
`oci://ghcr.io/streetfortress/charts/helm-umami` (public, from the GitHub
mirror) and `oci://forge.streetfortress.cloud/oss/helm-umami` (the SFI
forge, which also carries per-commit preview charts; see Releasing).

The first boot applies Umami's database migrations before the server starts
listening; the chart's startup probe allows up to three minutes for this.
Then port-forward (or enable `httpRoute`) and log in with upstream's default
credentials (`admin` / `umami`) — change them immediately.

## Secret contract

The chart never creates or templates secrets. `existingSecret` (default
`umami-env`) names a Secret in the release namespace, injected via
`envFrom`, that must carry:

| Key | Value |
|-----|-------|
| `DATABASE_URL` | `postgresql://<user>:<password>@<host>:5432/<db>` |
| `APP_SECRET` | A random string unique to the installation; secures auth tokens |

If the Secret is missing, pods stay in `CreateContainerConfigError` until
it appears.

The same contract is captured machine-readably in
[`forts.contract.yaml`](forts.contract.yaml), which ships at the chart root
inside the tarball. It is read by the [`fort`](https://github.com/streetfortress/forts)
CLI, which renders a fleet member's HTTPRoute, Secret inventory and
PostgreSQL tenant from it. Helm itself never reads the file (only
`templates/` is rendered), so a plain `helm install` is unaffected by it.

A worked example pairing this chart with a [CloudNativePG](https://cloudnative-pg.io)
cluster and a SOPS-encrypted Secret lives in the SFI fleet repo.

## Values

| Value | Default | Description |
|-------|---------|-------------|
| `image.registry` | `docker.umami.is` | Pull-through proxy for `ghcr.io`; same digests either way |
| `image.repository` | `umami-software/umami` | Upstream image |
| `image.tag` | `""` | Empty = `Chart.appVersion`, the pinned upstream Umami release |
| `image.pullPolicy` | `IfNotPresent` | |
| `existingSecret` | `umami-env` | Secret carrying `DATABASE_URL` and `APP_SECRET` (see above) |
| `replicas` | `1` | Umami is stateless; replicas scale without coordination |
| `port` | `3000` | Container port; also sets the `PORT` env |
| `env` | `{}` | Non-secret env vars, e.g. `DISABLE_TELEMETRY: "1"`, `TRACKER_SCRIPT_NAME` — see the [upstream list](https://docs.umami.is/docs/environment-variables) |
| `resources` | `{}` | Standard resource requests/limits |
| `httpRoute.enabled` | `false` | Render a Gateway API HTTPRoute for self-contained installs |
| `httpRoute.hostnames` | `[]` | |
| `httpRoute.parentRef.*` | | Gateway to attach to |
| `nameOverride` / `fullnameOverride` | `""` | Standard overrides; `fullnameOverride: umami` gives clean resource names |

## Versioning

Chart `version` and `appVersion` move independently: `version` is this
chart's semver, stamped from the git tag at release time; `appVersion` is
the upstream Umami release the chart is pinned to (and defaults its image
tag to), bumped deliberately in `Chart.yaml`. Health probes use upstream's
`/api/heartbeat` endpoint.

## Checks

`just check` runs what CI runs on every push (`.gitea/workflows/ci.yaml`):
`helm lint --strict`, then a render with defaults and one with
`httpRoute.enabled=true`, then a `helm package` that confirms
`forts.contract.yaml` rides in the tarball. The `ci / lint` context is the
status check for `main`'s branch protection. The GitHub mirror runs the same
checks on pull requests (`.github/workflows/ci.yml`).

## Releasing

`just tag X.Y.Z` tags HEAD and pushes the tag to the forge. Two workflows
package the chart with that version: `.gitea/workflows/release.yaml` pushes
it to `oci://forge.streetfortress.cloud/oss/helm-umami`, and, once the tag
reaches the GitHub mirror, `.github/workflows/release.yml` pushes it to
`oci://ghcr.io/streetfortress/charts/helm-umami` and publishes a GitHub
Release whose notes are the commit subjects since the previous tag.

Every pull request and every push to `main` also publishes an immutable
preview chart to the forge (`.gitea/workflows/chart-preview.yaml`):
`0.0.0-pr.<N>.<run>.g<sha>` for a PR, `0.0.0-main.<run>.g<sha>` for `main`.
`0.0.0-` sorts below every release, so no version pin picks one up by
accident; a fleet member follows a line with `fort add --follow-pr N` or
`--follow-main`.
