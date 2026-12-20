import { fileURLToPath } from 'node:url';

const config = fileURLToPath(new globalThis.URL('./tailwind.config.js', import.meta.url));

export default { plugins: { tailwindcss: { config } } };
