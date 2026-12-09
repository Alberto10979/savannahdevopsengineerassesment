# Task 6 — Manual production deployment

For automated releases, see the [CI/CD guide](CICD.md).

This deployment uses the Task 3 EC2 host and its Elastic IP,
`13.49.60.234`. Host Nginx serves the public HTTP origin. The web and API
containers publish ports 8080 and 3000 on loopback. PostgreSQL is reachable
from the application only on the Compose network.

Use [deploy/compose.yaml](compose.yaml) for EC2. The repository's root Compose
files are for building and testing on a developer machine. The EC2 file uses
the image tags in the bundled `release.env` and never pulls those application
images. Docker can pull the official `postgres:17` image if it is absent.

## Build and transfer from the laptop

Confirm the server architecture and prerequisites using your existing SSH key:

```bash
server=ubuntu@13.49.60.234
key="$HOME/Downloads/savannah-ec2.pem"
ssh -i "$key" "$server" 'uname -m; sudo docker compose version; sudo nginx -t'
```

This VM reports `x86_64`, so use `linux/amd64`. An `aarch64` VM would use
`linux/arm64`. If Docker is missing, install Docker Engine and the Compose
plugin from the [official Ubuntu Docker repository](https://docs.docker.com/engine/install/ubuntu/).

From the repository root in Bash, build and package both images and the
two deployment configuration files:

```bash
set -euo pipefail
release=$(date -u +manual-%Y%m%dT%H%M%SZ)
work=$(mktemp -d)
mkdir "$work/$release"
api_image="savannah-api:$release"
web_image="savannah-web:$release"

docker buildx build --platform linux/amd64 --provenance=false --load -t "$api_image" .
docker buildx build --platform linux/amd64 --provenance=false --load -t "$web_image" frontend
docker image inspect --format '{{join .RepoTags ", "}} {{.Os}}/{{.Architecture}}' "$api_image" "$web_image"

cp deploy/compose.yaml deploy/nginx.conf "$work/$release/"
printf 'API_IMAGE=%s\nWEB_IMAGE=%s\n' "$api_image" "$web_image" > "$work/$release/release.env"
docker image save "$api_image" "$web_image" | gzip -1 > "$work/$release/images.tar.gz"
tar -czf "$work/$release.tgz" -C "$work" "$release"
(cd "$work" && sha256sum "$release.tgz" > "$release.tgz.sha256")
scp -i "$key" "$work/$release.tgz" "$work/$release.tgz.sha256" "$server:"
printf 'Release: %s\n' "$release"
```

The transfer contains the images, image tags, Compose file, and Nginx
configuration. The database password stays on the VM.

## Create the VM-local environment file

Connect with `ssh -i "$key" "$server"`. Run this once for a fresh production
database. It refuses to generate a replacement password if the file already
exists, or if a production volume exists but the file is missing.

```bash
sudo bash <<'ROOT'
set -euo pipefail
install -d -o root -g root -m 0750 /etc/acquisitions
env_file=/etc/acquisitions/app.env
if [[ ! -e "$env_file" ]]; then
  if docker volume inspect savannah-production_postgres-data >/dev/null 2>&1; then
    echo 'Production database volume exists. Restore its matching app.env before continuing.' >&2
    exit 1
  fi
  umask 077
  set -o noclobber
  password=$(openssl rand -hex 32)
  printf 'POSTGRES_DB=acquisitions\nPOSTGRES_USER=acquisitions\nPOSTGRES_PASSWORD=%s\n' \
    "$password" > "$env_file"
fi
stat -c '%U:%G %a %n' "$env_file"
ROOT
```

Expected ownership and mode are `root:root 600 /etc/acquisitions/app.env`.
Compose reads this file with `--env-file` and reads the image tags from
`release.env`. The API and migrator get separate PostgreSQL connection
fields, with `PGHOST=db` and `PGPORT=5432`. The frontend receives no database
credentials.

The PostgreSQL image initializes its role, database, and password only on
an empty data directory. Editing `POSTGRES_PASSWORD` later changes what
Compose passes to the containers and can cause authentication failures.
To rotate a password, update the existing PostgreSQL role as well as
`app.env`, then recreate the API with the new environment. Keep the Compose
project `savannah-production` and volume `savannah-production_postgres-data`
across releases. Avoid using `down -v` on this project.

## Load the release and start the stack

On EC2, set `release` to the exact value printed on the laptop:

```bash
set -euo pipefail
release=manual-REPLACE_WITH_YOUR_RELEASE
cd "$HOME"
sha256sum -c "$release.tgz.sha256"
mkdir -p "$HOME/acquisitions/releases"
tar -xzf "$release.tgz" -C "$HOME/acquisitions/releases"
cd "$HOME/acquisitions/releases/$release"

sudo docker image load -i images.tar.gz

dc() {
  sudo docker compose --env-file /etc/acquisitions/app.env \
    --env-file release.env -f compose.yaml "$@"
}

dc config --quiet
dc up -d --wait db
dc up -d --no-deps migrate
dc wait migrate
dc logs migrate
```

Check that the migration container exited successfully. On an empty demo
database, seed once before starting the app:

```bash
dc run --rm --no-deps -T api node src/db/seed.js
```

Skip the seed on later releases, because rerunning the sample insert can
create duplicate rows. Now start the application and check readiness:

```bash
dc up -d --no-deps --wait api web
dc ps -a
curl -fsS http://127.0.0.1:3000/ready
```

Here the two `--no-deps` starts follow explicit checks for PostgreSQL and
migration. The Compose dependency conditions also enforce the startup order
when the whole project is started together.

## Replace the Nginx landing site

Run from the unpacked release directory. These commands assume the only
previous default HTTP site is the Ubuntu default symlink installed in Task 3.
The old site file at `/etc/nginx/sites-available/default` can be used to
restore the landing page.

```bash
sudo install -o root -g root -m 0644 nginx.conf /etc/nginx/sites-available/acquisitions
sudo ln -sfn /etc/nginx/sites-available/acquisitions /etc/nginx/sites-enabled/acquisitions
if [ -L /etc/nginx/sites-enabled/default ]; then
  sudo unlink /etc/nginx/sites-enabled/default
fi
sudo nginx -t && sudo systemctl reload nginx
```

If validation fails, review the error before reloading. To restore the initial
site, unlink `/etc/nginx/sites-enabled/acquisitions`, recreate the original
default symlink, then validate and reload.

## Verify from the laptop

```bash
origin=http://13.49.60.234
curl -fsS -o /dev/null -w 'Frontend HTTP %{http_code}\n' "$origin/"
curl -fsS "$origin/api/acquisitions"
curl -fsS "$origin/health"
curl -fsS "$origin/ready"
```

Expect frontend HTTP 200, three seeded records, `{"status":"ok"}` from
`/health`, and `{"status":"ready"}` from `/ready`. Readiness checks that the
database accepts the API's credentials and that the acquisitions table is
queryable. It returns HTTP 503 when that check fails. Open the same origin
in Chrome and verify the **Acquisitions** table shows all three sample rows.

## Verified manual release

Release `manual-20261209T105613Z` was transferred over SSH and its archive
checksum matched on EC2. PostgreSQL became healthy, the migration exited
with code 0, and the seed inserted three records. The database environment
file was `root:root` with mode `0600`, and the Nginx site configuration was
`root:root` with mode `0644`.

Public requests to `/`, `/api/acquisitions`, `/health`, and `/ready`
all succeeded. All three API integration tests passed against the Elastic
IP. Chrome rendered Kampala Retail Group, Lakeview Logistics, and Savanna
Foods in the Acquisitions table.
