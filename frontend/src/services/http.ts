import { ApiError } from '../api/types';

const env = import.meta.env as Record<string, string | undefined>;

/**
 * Where the backend lives, from VITE_API_BASE_URL (or REACT_APP_API_BASE_URL), such as https://localhost:7071/api.
 * Empty means the app runs on the demo data in the browser.
 */
export const settings = {
  baseUrl: (env.VITE_API_BASE_URL || env.REACT_APP_API_BASE_URL || '').replace(/\/+$/, ''),
  /** Supplies the signed-in user's access token. Real sign-in sets this in a later phase. */
  accessToken: (): string | null | Promise<string | null> => null,
};

export const usesServer = () => settings.baseUrl !== '';

/** Origin of the API, for SignalR hubs, which sit beside /api rather than under it. */
export const serverOrigin = () => settings.baseUrl.replace(/\/api$/, '');

/** Calls the backend and turns a ProblemDetails reply into an ApiError. */
export async function request<T>(path: string, init: RequestInit = {}): Promise<T> {
  const token = await settings.accessToken();
  const headers = new Headers(init.headers);
  if (token) headers.set('Authorization', `Bearer ${token}`);
  if (init.body && !(init.body instanceof FormData)) headers.set('Content-Type', 'application/json');
  let res: Response;
  try {
    res = await fetch(`${settings.baseUrl}${path}`, { ...init, headers });
  } catch {
    throw new ApiError(0, 'Could not reach the server. Check your connection and try again.');
  }
  if (!res.ok) {
    const problem = (await res.json().catch(() => null)) as { detail?: string; title?: string } | null;
    throw new ApiError(res.status, problem?.detail || problem?.title || 'Something went wrong. Try again.');
  }
  return (res.status === 204 ? undefined : await res.json()) as T;
}
