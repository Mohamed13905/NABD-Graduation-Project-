import { defineConfig } from 'vitest/config';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
  // REACT_APP_ is read too, for settings copied from a Create React App project.
  envPrefix: ['VITE_', 'REACT_APP_'],
  server: { port: 5173, strictPort: true },
  test: { environment: 'jsdom', setupFiles: './src/test/setup.ts', css: false },
});
