import appConfig from '../../vite.config';

// Serve the pinned OCR files over HTTP so service-worker fetches see them too.
export default {
  ...appConfig,
  publicDir: 'node_modules/.mizan-a3-public',
};
