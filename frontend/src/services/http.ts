import { ApiError } from '../api/types';

const env = import.meta.env as Record<string, string | undefined>;

/**
 * Where the backend lives, from VITE_API_BASE_URL (or REACT_APP_API_BASE_URL). In development use /api, which Vite
 * passes on to the backend, so the sign-in cookie stays on the page's own address. Empty means the demo data in the browser.
 */
export const settings = {
  baseUrl: (env.VITE_API_BASE_URL || env.REACT_APP_API_BASE_URL || '').replace(/\/+$/, ''),
  /** Which clinic to use, sent as X-NABD-Clinic. Empty lets the server choose its default clinic. */
  clinic: env.VITE_CLINIC_SLUG || env.REACT_APP_CLINIC_SLUG || '',
  /** Supplies the signed-in user's access token. Set by authService. */
  accessToken: (): string | null | Promise<string | null> => null,
  /** Gets a new access token after a 401. True when it worked. Set by authService. */
  refresh: (): Promise<boolean> => Promise.resolve(false),
};

export const usesServer = () => settings.baseUrl !== '';

/** Origin of the API, for SignalR hubs, which sit beside /api rather than under it. Empty means this page's own origin. */
export const serverOrigin = () => settings.baseUrl.replace(/\/api$/, '');

interface Options extends RequestInit {
  /** For the sign-in calls themselves: no token, and no second try after a 401. */
  anonymous?: boolean;
  /** Return the body as a file instead of JSON. */
  blob?: boolean;
}

/** Calls the backend and turns a ProblemDetails reply into an ApiError. A 401 gets one new token and one more try. */
export async function request<T>(path: string, init: Options = {}): Promise<T> {
  const { anonymous, blob, ...rest } = init;
  const send = async () => {
    const headers = new Headers(rest.headers);
    const token = anonymous ? null : await settings.accessToken();
    if (token) headers.set('Authorization', `Bearer ${token}`);
    if (settings.clinic) headers.set('X-NABD-Clinic', settings.clinic);
    if (rest.body && !(rest.body instanceof FormData)) headers.set('Content-Type', 'application/json');
    try {
      // The refresh cookie only travels to /api/auth. Other calls carry the token.
      return await fetch(`${settings.baseUrl}${path}`, { ...rest, headers, credentials: 'include' });
    } catch {
      throw new ApiError(0, 'Could not reach the server. Check your connection and try again.');
    }
  };
  let res = await send();
  if (res.status === 401 && !anonymous && (await settings.refresh())) res = await send();
  if (!res.ok) {
    const problem = (await res.json().catch(() => null)) as { detail?: string; title?: string; code?: string } | null;
    throw new ApiError(res.status, problem?.detail || problem?.title || 'Something went wrong. Try again.', problem?.code);
  }
  if (blob) return (await res.blob()) as T;
  return (res.status === 204 || res.headers.get('Content-Length') === '0' ? undefined : await res.json()) as T;
}
