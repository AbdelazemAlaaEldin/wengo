import { createMemoryRepository } from './memoryRepository.js';
import { createMongoRepository } from './mongoRepository.js';

export async function createRepository(config) {
  if (config.dataSource === 'mongo') {
    if (!config.mongo.uri) {
      throw new Error('DATA_SOURCE=mongo but MONGODB_URI is empty. Set MONGODB_URI or use DATA_SOURCE=memory.');
    }
    return createMongoRepository(config);
  }
  return createMemoryRepository(config);
}
