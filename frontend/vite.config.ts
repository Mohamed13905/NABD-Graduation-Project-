import { fileURLToPath } from 'node:url';
import { loadEnv } from 'vite';
import { defineConfig } from 'vitest/config';
import react from '@vitejs/plugin-react';

export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, fileURLToPath(new URL('.', import.meta.url)), ['VITE_', 'REACT_APP_']);
  // With VITE_API_BASE_URL=/api, the dev server passes /api and /hubs on to the backend. The browser then sees one address,
  // which the backend's sign-in cookie needs (it is SameSite=Strict and limited to /api/auth).
  const target = env.VITE_API_PROXY_TARGET || 'https://localhost:7071';
  const proxy = { target, changeOrigin: true, secure: false };
  return {
    plugins: [react()],
    // REACT_APP_ is read too, for settings copied from a Create React App project.
    envPrefix: ['VITE_', 'REACT_APP_'],
    server: { port: 5173, strictPort: true, proxy: { '/api': proxy, '/hubs': { ...proxy, ws: true } } },
    test: { environment: 'jsdom', setupFiles: './src/test/setup.ts', css: false },
  };
});
