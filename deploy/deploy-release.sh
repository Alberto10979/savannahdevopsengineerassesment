#!/usr/bin/env bash
set -euo pipefail

release_id=${1:?Release ID required}
expected_digest=${2:?Release SHA-256 required}
region=${3:?AWS Region required}
bucket=${4:?S3 bucket required}
[[ "$release_id" =~ ^[0-9a-f]{40}-[0-9]+-[0-9]+$ ]]
[[ "$expected_digest" =~ ^[0-9a-f]{64}$ ]]
[[ -r /etc/acquisitions/app.env ]]
[[ $(uname -m) == x86_64 ]]

umask 077
base=/opt/acquisitions
install -d -m 0750 "$base/releases"
exec 9>"$base/deploy.lock"
flock -n 9
stage=$(mktemp -d "$base/.deploy.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT

aws s3 cp "s3://$bucket/releases/$release_id/release.tgz" "$stage/release.tgz"   --region "$region" --only-show-errors
printf '%s  %s\n' "$expected_digest" "$stage/release.tgz" | sha256sum --check

tar -xOzf "$stage/release.tgz" images.tar | docker image load
release_dir="$base/releases/$release_id"
install -d -m 0750 "$release_dir"
tar -xOzf "$stage/release.tgz" compose.yaml > "$stage/compose.yaml"
install -m 0600 "$stage/compose.yaml" "$release_dir/compose.yaml"
printf 'API_IMAGE=savannah-api:%s\nWEB_IMAGE=savannah-web:%s\n' \
  "$release_id" "$release_id" > "$release_dir/release.env"

dc() {
  docker compose --env-file /etc/acquisitions/app.env \
    --env-file "$release_dir/release.env" -f "$release_dir/compose.yaml" "$@" </dev/null
}

dc config --quiet
dc up -d --wait db
dc up -d --no-deps migrate
dc wait migrate
dc up -d --no-deps --wait api web
curl -fsS --max-time 10 http://127.0.0.1/ready
ln -sfnT "$release_dir" "$base/current"
printf '\nDeployed release %s\n' "$release_id"
