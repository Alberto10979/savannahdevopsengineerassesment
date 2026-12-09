# Acquisitions dashboard

## Run the full stack locally

Use `scripts/dev.sh` to build and start the development stack. It loads
`.env.development` and combines `compose.yaml` with
`docker-compose.development.yaml` to enable the local Nginx proxy.

If the env file is missing on a fresh checkout, create it from the example
and set a password before the first startup. Use `.env.production` for the
production stack.

```sh
cp -n .env.compose.example .env.development
chmod 600 .env.development
```

Git ignores both env files. Keep passwords single-quoted if they include
literal characters such as `$`. Both scripts accept Compose subcommands.
With no arguments, they run `up --build -d`.

```sh
npm run docker:dev
./scripts/dev.sh ps -a
./scripts/dev.sh logs migrate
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
./scripts/dev.sh exec -T api node src/db/seed.js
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
  ./scripts/dev.sh restart db api web
  curl -fsS --retry 12 --retry-all-errors --retry-delay 1 \
    http://127.0.0.1:8080/api/acquisitions > "$snapshots/after"
  diff -u "$snapshots/before" "$snapshots/after"
)
```

No diff means the same rows survived the restart. The named volume also
survives `./scripts/dev.sh down`. To test a fresh empty database while keeping existing
data, stop the current stack with `./scripts/dev.sh down`, then start a new project
with `COMPOSE_PROJECT_NAME=acquisitions-fresh ./scripts/dev.sh`.

## Production routing

For the EC2 release workflow, use the [manual deployment guide](deploy/README.md).

Use `scripts/prod.sh` to load `.env.production` and combine `compose.yaml`
with `docker-compose.production.yaml`. This starts the production project
without the development proxy. The projects have separate database volumes
and share the same published ports, so stop one before starting the other.
On the deployment host, create `.env.production` from the example if needed
and set its password before startup.

```sh
./scripts/dev.sh down   # If development is running on this host
npm run docker:prod
./scripts/prod.sh ps -a
```

The web container serves React on `127.0.0.1:8080`, and the API is published
on `127.0.0.1:3000`.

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
