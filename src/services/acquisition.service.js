import { findAllAcquisitions } from '../models/acquisition.model.js';

export async function getAcquisitions() {
  return findAllAcquisitions();
}
