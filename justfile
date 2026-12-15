# Local checks (mirror what a consumer or CI would run).
lint:
    helm lint --strict .

template:
    helm template umami .

# What CI runs on every push (.gitea/workflows/ci.yaml): strict lint, then
# a render with defaults and one with the optional HTTPRoute enabled, so
# every template is exercised.
check: lint
    helm template umami . > /dev/null
    helm template umami . --set httpRoute.enabled=true | grep -q '^kind: HTTPRoute$'
    @echo "ok: lint + template (default, httpRoute.enabled=true)"

# Release
# Tag HEAD for release and push the tag to the internal gitea remote — the
# tag push triggers Gitea Actions (.gitea/workflows/release.yaml), which
# packages the chart with version ${TAG#v} and pushes it to the gitea OCI
# registry. Chart version is independent of the pinned upstream Umami
# release (Chart.yaml appVersion), which is bumped by hand. Accepts "1.2.3"
# or "v1.2.3" — any leading v is stripped before re-adding, so "vv1.2.3"
# can't happen. Fetches first (pruning tags deleted on the remote) and
# refuses to tag unless HEAD is exactly <remote>/main, so a stale checkout
# can't ship a release.
tag version:
    #!/usr/bin/env bash
    set -euo pipefail
    remote=$(git remote -v | awk '/gitea\.zen\.lofi.*\(push\)/ {print $1; exit}')
    [[ -n "$remote" ]] || { echo "error: no gitea.zen.lofi remote configured" >&2; exit 1; }
    v="{{version}}"
    v="${v#v}"
    [[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] \
        || { echo "error: 'v$v' is not vX.Y.Z semver" >&2; exit 1; }
    git fetch "$remote" --tags --prune --prune-tags
    [[ "$(git rev-parse HEAD)" == "$(git rev-parse "$remote/main")" ]] \
        || { echo "error: HEAD is not at $remote/main — pull first" >&2; exit 1; }
    git tag "v$v" && git push "$remote" "v$v"
