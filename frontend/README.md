# Acquisitions dashboard

The dashboard uses the Vite React JavaScript template. Vite requires Node.js
20.19+ on the Node 20 line or 22.12+ on the Node 22 line and later supported
releases. This project was checked with Node.js 22.22.1.
[See the Vite setup guide](https://vite.dev/guide/#scaffolding-your-first-vite-project).

## Local startup

Run each block from the repository root in a separate terminal. The root
`.env` must define `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`, and
`DATABASE_URL` for the Compose database on `127.0.0.1:5433`.

### Terminal 1 · PostgreSQL

```sh
docker compose up -d --wait postgres
```

### Terminal 2 · API

```sh
npm ci
node --env-file=.env ./node_modules/drizzle-kit/bin.cjs migrate
# Run once against a fresh database to add the sample rows.
node --env-file=.env src/db/seed.js
PORT=3000 npm start
```

### Terminal 3 · Vite

```sh
cd frontend
npm ci
npm run dev
```

Open http://localhost:5173/ to see Kampala Retail Group, Lakeview Logistics,
and Savanna Foods. Stop the API and reload to check the error message.

The browser fetches `/api/acquisitions` on the page's origin. In development,
Vite forwards `/api` to `http://localhost:3000`. In production, Nginx
serves the built page and forwards `/api/` to the API on the same host.
This setup needs no frontend `.env` file. Vite exposes `VITE_*` values to
browser code, so treat them as public and keep secrets in the API environment.
[See Vite's environment variable guide](https://vite.dev/guide/env-and-mode).

## Production build

```sh
cd frontend
npm ci
npm run build
```

Serve the contents of `dist/` from `/var/www/acquisitions` using
`nginx.conf` as a server configuration in Nginx, and run the API on the
same host on port 3000. No frontend hosting or registry account is required.
