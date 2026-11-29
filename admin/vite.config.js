import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

// The panel is served by the backend at /admin. In development `npm run dev`
// proxies API calls to the backend on localhost:8080.
export default defineConfig({
  base: '/admin/',
  plugins: [react()],
  server: {
    proxy: { '/api': 'http://localhost:8080' },
  },
});
