# Local checks (mirror what a consumer or CI would run).
lint:
    helm lint --strict .

template:
    helm template umami .

# What CI runs on every push (.gitea/workflows/ci.yaml): strict lint, then
# a render with defaults and one with the optional HTTPRoute enabled, so
# every template is exercised. Then the release workflow's gate: a
# `helm package` into a temp dir, and the tarball must carry
# forts.contract.yaml at the chart root (sfi/staging#68 found 0.1.2
# without it, because .helmignore dropped the old file).
check: lint
    #!/usr/bin/env bash
    set -euo pipefail
    helm template umami . > /dev/null
    helm template umami . --set httpRoute.enabled=true | grep -q '^kind: HTTPRoute$'
    dist=$(mktemp -d); trap 'rm -rf "$dist"' EXIT
    helm package . --version 0.0.0-check -d "$dist" > /dev/null
    tar tzf "$dist/helm-umami-0.0.0-check.tgz" | grep -qx 'helm-umami/forts.contract.yaml'
    echo "ok: lint + template (default, httpRoute.enabled=true) + package carries forts.contract.yaml"

# Release
# Tag HEAD and push the tag to the forge remote. Accepts "1.2.3" or
# "v1.2.3". Fetches first (pruning tags deleted on the remote) and refuses
# to tag unless HEAD is exactly <remote>/main, so a stale checkout can't
# ship a release.
tag version:
    #!/usr/bin/env bash
    set -euo pipefail
    remote=$(git remote -v | awk '/forge\.streetfortress\.cloud.*\(push\)/ {print $1; exit}')
    [[ -n "$remote" ]] || { echo "error: no forge.streetfortress.cloud remote configured" >&2; exit 1; }
    v="{{version}}"
    v="${v#v}"
    [[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] \
        || { echo "error: 'v$v' is not vX.Y.Z semver" >&2; exit 1; }
    git fetch "$remote" --tags --prune --prune-tags
    [[ "$(git rev-parse HEAD)" == "$(git rev-parse "$remote/main")" ]] \
        || { echo "error: HEAD is not at $remote/main — pull first" >&2; exit 1; }
    git tag "v$v" && git push "$remote" "v$v"

