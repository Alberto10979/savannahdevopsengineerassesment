import { fileURLToPath } from 'node:url';
import { migrate } from 'drizzle-orm/node-postgres/migrator';
import { db, pool } from '../config/database.js';

const migrationsFolder = fileURLToPath(new URL('../../drizzle/', import.meta.url));

try {
  await migrate(db, { migrationsFolder });
  console.log('Database migrations complete.');
} finally {
  await pool.end();
}
