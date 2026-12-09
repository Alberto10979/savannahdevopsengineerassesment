import { getAcquisitions } from '../services/acquisition.service.js';

export async function listAcquisitions(_request, response, next) {
  try {
    const acquisitions = await getAcquisitions();
    response.status(200).json(acquisitions);
  } catch (error) {
    next(error);
  }
}
