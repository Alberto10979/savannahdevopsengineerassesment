import { acquisitions } from './schema.js';
import { db, pool } from '../config/database.js';

const sampleAcquisitions = [
  { name: 'Kampala Retail Group', status: 'pending' },
  { name: 'Lakeview Logistics', status: 'approved' },
  { name: 'Savanna Foods', status: 'reviewing' },
];

try {
  await db.insert(acquisitions).values(sampleAcquisitions).onConflictDoNothing();
  console.log(`Seed checked ${sampleAcquisitions.length} acquisition records.`);
} finally {
  await pool.end();
}
