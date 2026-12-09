import express from 'express';
import { acquisitionRouter } from './routes/acquisition.routes.js';

export const app = express();

app.use(express.json());

app.get('/health', (_request, response) => {
  response.status(200).json({ status: 'ok' });
});

app.get('/api', (_request, response) => {
  response.status(200).json({ message: 'Acquisitions API' });
});

app.use('/api/acquisitions', acquisitionRouter);
