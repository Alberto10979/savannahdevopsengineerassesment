import pg from 'pg';
import { drizzle } from 'drizzle-orm/node-postgres';

const { Pool } = pg;

const { DATABASE_URL, PGHOST, PGPORT, PGDATABASE, PGUSER, PGPASSWORD } = process.env;

if (!DATABASE_URL && !(PGHOST && PGPORT && PGDATABASE && PGUSER && PGPASSWORD)) {
  throw new Error('Set DATABASE_URL or PGHOST, PGPORT, PGDATABASE, PGUSER, and PGPASSWORD');
}

const connection = DATABASE_URL
  ? { connectionString: DATABASE_URL }
  : {
      host: PGHOST,
      port: Number(PGPORT),
      database: PGDATABASE,
      user: PGUSER,
      password: PGPASSWORD,
    };

export const pool = new Pool({
  ...connection,
  connectionTimeoutMillis: 3000,
  idleTimeoutMillis: 10000,
  max: 10,
});

export const db = drizzle(pool);
