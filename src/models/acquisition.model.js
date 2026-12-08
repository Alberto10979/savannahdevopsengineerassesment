import { acquisitions } from '../db/schema.js';
import { db } from '../config/database.js';

export async function findAllAcquisitions() {
  return db.select().from(acquisitions).orderBy(acquisitions.createdAt);
}
