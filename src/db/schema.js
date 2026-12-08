import { pgTable, serial, text, timestamp } from 'drizzle-orm/pg-core';

export const acquisitions = pgTable('acquisitions', {
  id: serial('id').primaryKey(),
  name: text('name').notNull(),
  status: text('status').notNull(),
  createdAt: timestamp('created_at', { withTimezone: true })
    .notNull()
    .defaultNow(),
});
