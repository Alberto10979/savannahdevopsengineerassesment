import { app } from './app.js';

export function startServer(port = process.env.PORT || 3000) {
  return app.listen(port, () => {
    console.log(`API listening on http://localhost:${port}`);
  });
}
