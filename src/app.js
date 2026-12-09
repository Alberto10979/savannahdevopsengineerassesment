import express from 'express';
import { pool } from './config/database.js';
import { acquisitionRouter } from './routes/acquisition.routes.js';

export const app = express();

app.use(express.json());

app.get('/health', (_request, response) => {
  response.status(200).json({ status: 'ok' });
});

app.get('/ready', async (_request, response) => {
  try {
    await pool.query('SELECT 1 FROM acquisitions LIMIT 1');
    response.status(200).json({ status: 'ready' });
  } catch {
    response.status(503).json({ status: 'unavailable' });
  }
});

app.get('/api', (_request, response) => {
  response.status(200).json({ message: 'Acquisitions API' });
});

app.use('/api/acquisitions', acquisitionRouter);
