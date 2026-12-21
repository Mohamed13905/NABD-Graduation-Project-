import { expect, it } from 'vitest';
import { ar } from './ar';

const files = import.meta.glob<string>(['../**/*.{ts,tsx}', '!../**/*.test.*', '!./**'], { query: '?raw', import: 'default', eager: true });
const keys = new Set<string>();
for (const source of Object.values(files)) {
  for (const m of source.matchAll(/\b(?:t|tk)\((?:'([^']+)'|"([^"]+)")|ApiError\(\d+, '([^']+)'/g)) keys.add(m[1] ?? m[2] ?? m[3]);
}

it('has Arabic for every text in the app', () => {
  expect(keys.size).toBeGreaterThan(300);
  expect([...keys].filter((k) => !ar[k])).toEqual([]);
});

it('has no unused Arabic entries', () => {
  expect(Object.keys(ar).filter((k) => !keys.has(k))).toEqual([]);
});

it('keeps the same placeholders in both languages', () => {
  const vars = (s: string) => (s.match(/{{\w+}}/g) ?? []).sort().join();
  expect(Object.entries(ar).filter(([en, arabic]) => vars(en) !== vars(arabic))).toEqual([]);
});
