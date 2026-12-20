import { createSeed, DEMO_PASSWORD, type Db } from './seed';
import { localDate } from './slots';

const KEY = 'nabd.mock.v2';
const listeners = new Set<() => void>();
/** Blob URLs only work in the page that created them, so they are never saved. */
const liveUrls = new Map<string, string>();

export async function hash(value: string): Promise<string> {
  const bytes = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(`nabd-mock:${value}`));
  return [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

let cache: Db | null = null;

async function seed(): Promise<Db> {
  const db = createSeed(new Date());
  const demoHash = await hash(DEMO_PASSWORD);
  db.users.forEach((u) => (u.passwordHash = demoHash));
  return db;
}

let seeding: Promise<Db> | null = null;

export async function load(): Promise<Db> {
  if (cache) return cache;
  try {
    const raw = localStorage.getItem(KEY);
    const saved = raw ? (JSON.parse(raw) as Db) : null;
    // Demo data is dated relative to today, so it is rebuilt each day.
    if (saved?.seedDate === localDate(new Date())) return (cache = saved);
  } catch {
    /* unreadable demo data: start again */
  }
  // Requests made at the same time must share one new data set.
  seeding ??= seed().then((db) => {
    cache = db;
    seeding = null;
    save();
    return db;
  });
  return seeding;
}

export function save(): void {
  try {
    localStorage.setItem(KEY, JSON.stringify(cache));
  } catch {
    /* storage full or blocked: keep working in memory */
  }
}

export function notify(): void {
  listeners.forEach((l) => l());
}

export function subscribe(listener: () => void): () => void {
  listeners.add(listener);
  return () => listeners.delete(listener);
}

// Another tab changed the data: lets a patient tab and a doctor tab update each other.
window.addEventListener('storage', (e) => {
  if (e.key === KEY) {
    cache = null;
    notify();
  }
});

export const rememberUrl = (id: string, url: string) => liveUrls.set(id, url);
export const liveUrl = (id: string) => liveUrls.get(id);

export async function resetStore(): Promise<void> {
  localStorage.removeItem(KEY);
  sessionStorage.clear();
  cache = null;
  await load();
}
