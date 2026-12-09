# Acquisitions dashboard

## Run the full stack locally

From the repository root, create a Compose env file for this stack and edit
`POSTGRES_PASSWORD` before the first startup.

```sh
cp -n .env.compose.example .env.compose
chmod 600 .env.compose
```

The copy command preserves an existing file. Keep the password single-quoted
to preserve literal characters such as `$`. Git ignores `.env.compose`.

Use the following shell function to select the env file and enable the
Compose-only Nginx proxy. Run the remaining local commands in the same shell.

```sh
dc() {
  docker compose --env-file .env.compose -f compose.yaml -f compose.local.yaml "$@"
}

dc up --build -d
dc ps -a
dc logs migrate
```

On a fresh start, PostgreSQL initializes an empty named volume. Compose waits
for PostgreSQL to pass its health check, runs the committed Drizzle SQL through
the runtime migrator, and starts the API only after `migrate` exits successfully.
An `Exited (0)` migration container is expected. Free up ports 3000 and 8080
before starting the stack if another local process is using them.

`--env-file` provides values for Compose interpolation. PostgreSQL receives
the three `POSTGRES_*` values. The API and migrator receive `PGHOST=db`,
`PGPORT=5432`, and the database name, user, and password in separate `PG*`
fields. Only the API receives `PORT=3000`. The frontend receives no database
settings and needs no frontend env file. Keep any conflicting exported
`POSTGRES_*` variables out of the shell, as they take precedence over the file.
The PostgreSQL image uses the supplied credentials when initializing an empty
volume.

The schema starts empty. Run the seed once per empty database to add the demo
rows, then open http://127.0.0.1:8080/.

```sh
dc exec -T api node src/db/seed.js
curl -fsS http://127.0.0.1:3000/api/acquisitions
curl -fsS http://127.0.0.1:8080/api/acquisitions
```

Both requests should return the same three acquisitions. The browser fetches
`/api/acquisitions` from port 8080, where the local Nginx override forwards
`/api` to `api:3000` on the Compose network. PostgreSQL has no published
host port.

## Verify persistence

Save the API response, restart the database and application containers,
and compare the response after PostgreSQL comes back.

```sh
(
  set -e
  snapshots=$(mktemp -d)
  trap 'rm -f "$snapshots/before" "$snapshots/after"; rmdir "$snapshots"' EXIT
  curl -fsS http://127.0.0.1:8080/api/acquisitions > "$snapshots/before"
  dc restart db api web
  curl -fsS --retry 12 --retry-all-errors --retry-delay 1 \
    http://127.0.0.1:8080/api/acquisitions > "$snapshots/after"
  diff -u "$snapshots/before" "$snapshots/after"
)
```

No diff means the same rows survived the restart. The named volume also
survives `dc down`. To test a fresh empty database while keeping existing
data, use a new project name, for example `dc -p acquisitions-fresh up --build -d`
after stopping the current stack with `dc down`.

## Production routing

Start the base Compose file with the deployment's env file and omit the local
override. The web container serves the React build on `127.0.0.1:8080`,
and Express listens on `127.0.0.1:3000`.

```sh
docker compose --env-file .env.compose -f compose.yaml up --build -d
```

Inside the public site's Nginx server block on the host, use these locations.
Configure the server name and TLS for the public site on that host.

```nginx
location ~ ^/api(?:/|$) {
    proxy_pass http://127.0.0.1:3000;
}

location / {
    proxy_pass http://127.0.0.1:8080;
}
```

Host Nginx is the public origin for both routes. The browser still requests
`/api/acquisitions` using the same origin as the page.

## Docker images

| Image | Use |
| --- | --- |
| `node:22-bookworm-slim` | API runtime base and React build stage |
| `nginx:stable-alpine` | Frontend runtime base |
| `postgres:17` | PostgreSQL |
| `savannah-api:local` | Locally built API image shared by the API and migrator |
| `savannah-web:local` | Locally built Nginx image with the React build |

Both builds use `npm ci` with their committed lockfiles. The API runs as the
image's non-root `node` user. [Docker Compose startup order](https://docs.docker.com/compose/how-tos/startup-order)
