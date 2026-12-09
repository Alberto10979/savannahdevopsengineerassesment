import { Router } from 'express';
import { listAcquisitions } from '../controllers/acquisition.controller.js';

export const acquisitionRouter = Router();

acquisitionRouter.get('/', listAcquisitions);
