/** Same version and defaults as the original page. The prefix keeps these names apart from Bootstrap's. */
export default {
  prefix: 'tw-',
  // "relative" reads these paths from this file, so the dev server works from any folder.
  content: { relative: true, files: ['./index.html', './src/**/*.{ts,tsx}', '!./src/**/*.test.*'] },
  // Only these two weights exist, so a bold class cannot be generated.
  theme: {
    fontWeight: { normal: '400', medium: '500' },
    // The clinic's brand colours, set at runtime from its settings. See app/Branding.tsx.
    extend: {
      colors: {
        brand: 'rgb(var(--nabd-primary) / <alpha-value>)',
        'brand-deep': 'rgb(var(--nabd-primary-deep) / <alpha-value>)',
        'brand-dark': 'rgb(var(--nabd-primary-dark) / <alpha-value>)',
        brand2: 'rgb(var(--nabd-secondary) / <alpha-value>)',
        'brand-soft': 'rgb(var(--nabd-soft) / <alpha-value>)',
      },
    },
  },
  corePlugins: { container: false },
};
