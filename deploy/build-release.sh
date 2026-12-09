#!/usr/bin/env bash
set -euo pipefail

release_id=${1:?Usage: build-release.sh RELEASE_ID OUTPUT_DIRECTORY}
output_dir=${2:?Usage: build-release.sh RELEASE_ID OUTPUT_DIRECTORY}
[[ "$release_id" =~ ^[0-9a-f]{40}-[0-9]+-[0-9]+$ ]]
mkdir -p "$output_dir"
output_dir=$(cd "$output_dir" && pwd)
cd "$(dirname "$0")/.."

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
api_image="savannah-api:$release_id"
web_image="savannah-web:$release_id"

docker buildx build --platform linux/amd64 --provenance=false --load -t "$api_image" .
docker buildx build --platform linux/amd64 --provenance=false --load -t "$web_image" frontend
docker image save "$api_image" "$web_image" > "$work/images.tar"
cp deploy/compose.yaml "$work/compose.yaml"
tar -C "$work" -cf - compose.yaml images.tar | gzip -1 > "$output_dir/release.tgz"
(cd "$output_dir" && sha256sum release.tgz > release.tgz.sha256)
