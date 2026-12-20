/** Same version and defaults as the original page. The prefix keeps these names apart from Bootstrap's. */
export default {
  prefix: 'tw-',
  // "relative" reads these paths from this file, so the dev server works from any folder.
  content: { relative: true, files: ['./index.html', './src/**/*.{ts,tsx}', '!./src/**/*.test.*'] },
  // Only these two weights exist, so a bold class cannot be generated.
  theme: { fontWeight: { normal: '400', medium: '500' } },
  corePlugins: { container: false },
};
