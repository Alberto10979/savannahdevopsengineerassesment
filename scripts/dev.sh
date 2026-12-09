#!/bin/sh
set -eu

cd "$(dirname -- "$0")/.."

if [ "$#" -eq 0 ]; then
  set -- up --build -d
fi

exec docker compose --env-file .env.development \
  -f compose.yaml -f docker-compose.development.yaml "$@"
