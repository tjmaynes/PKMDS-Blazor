#!/usr/bin/env bash
set -euo pipefail

usage() {
    echo "A remote registry destination is required." >&2
    echo "Usage: $0 REGISTRY[/REPOSITORY[:TAG]]" >&2
    echo "Example: $0 registry.example.com/team/pkmds:1.0.1" >&2
    exit 2
}

[[ $# -eq 1 ]] || usage
destination=${1#https://}
destination=${destination%/}
registry=${destination%%/*}
[[ $registry =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*(:[0-9]+)?$ ]] || usage
[[ $registry == *.* || $registry == *:* || $registry == localhost ]] || usage

if [[ $destination != */* ]]; then
    destination="$registry/pkmds"
fi
image=${destination#*/}
[[ $image =~ ^[a-z0-9]+((/|[.]|__?|-+)[a-z0-9]+)*(:[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127})?$ ]] || usage

cd "$(dirname "$0")/.."
revision=$(git rev-parse HEAD)
if [[ $image != *:* ]]; then
    destination="$destination:${revision:0:12}"
fi

# A fresh local list prevents a retry from publishing stale platform images.
digest_file=$(mktemp)
manifest="localhost/pkmds-build:${digest_file##*/}"
cleanup() {
    podman manifest rm "$manifest" >/dev/null 2>&1 || true
    rm -f "$digest_file"
}
trap cleanup EXIT

podman build --platform linux/amd64,linux/arm64 --manifest "$manifest" \
    --build-arg "REVISION=$revision" --build-arg "VERSION=${destination##*:}" .
podman manifest push --all --digestfile "$digest_file" "$manifest" "docker://$destination"
printf 'Published %s\n%s@%s\n' "$destination" "${destination%:*}" "$(cat "$digest_file")"
