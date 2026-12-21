import { api, ApiError, type Role, type User } from '../api';
import { DEMO_PASSWORD } from '../api/mock/seed';
import { request, settings, usesServer } from './http';

export interface RegisterInput { name: string; email: string; password: string; gender: 'm' | 'f'; dob: string }

/** Every sign-in call the app makes. The server version keeps the access token in memory only. */
export interface AuthService {
  /** The signed-in user, or nothing. On the server this uses the refresh cookie, so a reload keeps the user signed in. */
  me(): Promise<User | null>;
  login(email: string, password: string, remember?: boolean): Promise<User>;
  /** Sends the email code. Confirm it with {@link verifyEmail}. */
  register(input: RegisterInput): Promise<void>;
  verifyEmail(email: string, code: string): Promise<User>;
  /** Sends the last code for this email again. */
  resendCode(email: string): Promise<void>;
  /** Sends a password reset code. The answer is the same whether or not the account exists. */
  requestReset(email: string): Promise<void>;
  resetPassword(email: string, code: string, password: string): Promise<void>;
  logout(): Promise<void>;
}

export const mockAuth: AuthService = {
  me: () => api.me(),
  login: (email, password, remember) => api.login(email, password, remember),
  register: (input) => api.register(input),
  verifyEmail: (email, code) => api.verifyOtp(email, code),
  resendCode: (email) => api.sendOtp(email),
  requestReset: (email) => api.sendOtp(email),
  resetPassword: (email, code, password) => api.resetPassword(email, code, password),
  logout: () => api.logout(),
};

// ---- The backend: /api/auth, with the refresh token in an HTTP-only cookie. See docs/contracts/api.md ----

interface ServerMe {
  id: string; nameEn: string; nameAr: string; email: string; role: 'patient' | 'doctor' | 'admin' | 'platform_admin';
  patientId?: string | null; doctorId?: string | null; specialtyKeys: string[]; canUsePhysicalTherapy: boolean;
}
interface ServerSession { accessToken: string; expiresAt: string; user: ServerMe }

const ROLES: Record<ServerMe['role'], Role> = { patient: 'Patient', doctor: 'Doctor', admin: 'Admin', platform_admin: 'Admin' };

export const fromServerUser = (u: ServerMe): User => ({
  id: u.id, nameEn: u.nameEn, nameAr: u.nameAr, email: u.email, role: ROLES[u.role],
  patientId: u.patientId ?? undefined, doctorId: u.doctorId ?? undefined, specialtyKeys: u.specialtyKeys, canUsePhysicalTherapy: u.canUsePhysicalTherapy,
});

/** Refresh this long before the token expires. */
const EARLY_MS = 60_000;

let session: { token: string; expiresAt: number; user: User } | null = null;
let timer: ReturnType<typeof setTimeout> | undefined;
let refreshing: Promise<boolean> | null = null;
/** Challenge ids from register, forgot-password and login-code, by email. Never stored. */
const challenges = new Map<string, string>();
const ended = new Set<() => void>();

const key = (email: string) => email.trim().toLowerCase();

/** Called when the session ends by itself, such as when the refresh cookie expired, or when another tab signed in as someone else. */
export function onSessionEnded(listener: () => void): () => void {
  ended.add(listener);
  return () => ended.delete(listener);
}

function start(s: ServerSession): User {
  const user = fromServerUser(s.user);
  session = { token: s.accessToken, expiresAt: Date.parse(s.expiresAt), user };
  clearTimeout(timer);
  timer = setTimeout(() => void refresh(), Math.max(session.expiresAt - Date.now() - EARLY_MS, 5_000));
  return user;
}

function clear(notify: boolean): void {
  const had = session !== null;
  session = null;
  clearTimeout(timer);
  if (notify && had) ended.forEach((listener) => listener());
}

/** One refresh at a time. A 409 means another tab used the cookie first, which leaves a new one for us: try once more. */
function refresh(): Promise<boolean> {
  refreshing ??= (async () => {
    for (let attempt = 0; attempt < 2; attempt++) {
      try {
        const before = session?.user.id;
        const user = start(await request<ServerSession>('/auth/refresh', { method: 'POST', anonymous: true }));
        // Tabs share one cookie. If another tab signed in as someone else, this tab now shows that user.
        if (before && before !== user.id) ended.forEach((listener) => listener());
        return true;
      } catch (e) {
        if (!(e instanceof ApiError && e.code === 'token.already_rotated')) break;
      }
    }
    clear(true);
    return false;
  })().finally(() => { refreshing = null; });
  return refreshing;
}

const post = <T>(path: string, body: object) => request<T>(path, { method: 'POST', body: JSON.stringify(body), anonymous: true });

function challenge(email: string): string {
  const id = challenges.get(key(email));
  if (!id) throw new ApiError(400, 'Ask for a new code first.');
  return id;
}

export const httpAuth: AuthService = {
  async me() {
    if (session && session.expiresAt - Date.now() > EARLY_MS) return session.user;
    return (await refresh()) ? session!.user : null;
  },
  login: async (email, password) => start(await post<ServerSession>('/auth/login', { email: email.trim(), password })),
  async register(input) {
    const name = input.name.trim();
    const { challengeId } = await post<{ challengeId: string }>('/auth/register', {
      nameEn: name, nameAr: name, email: input.email.trim(), password: input.password, dateOfBirth: input.dob, gender: input.gender === 'f' ? 'female' : 'male',
    });
    challenges.set(key(input.email), challengeId);
  },
  async verifyEmail(email, code) {
    const user = start(await post<ServerSession>('/auth/verify-otp', { challengeId: challenge(email), code }));
    challenges.delete(key(email));
    return user;
  },
  resendCode: (email) => post<void>('/auth/resend-otp', { challengeId: challenge(email) }),
  async requestReset(email) {
    const { challengeId } = await post<{ challengeId: string }>('/auth/forgot-password', { email: email.trim() });
    challenges.set(key(email), challengeId);
  },
  async resetPassword(email, code, password) {
    await post<void>('/auth/reset-password', { challengeId: challenge(email), code, newPassword: password });
    challenges.delete(key(email));
  },
  /** Signs out here even when the server cannot be reached. The cookie then simply expires. */
  async logout() {
    await request<void>('/auth/logout', { method: 'POST', anonymous: true }).catch(() => undefined);
    clear(false);
    await api.logout();
  },
};

/** The demo account used by screens that still run on demo data, by the doctor's specialty. */
const DEMO_DOCTORS: Record<string, string> = {
  internal_medicine: 'sara', dermatology: 'hala', ent: 'youssef', orthopedics: 'ahmed', physical_therapy: 'mariam',
};

/**
 * Screens not yet connected to the server keep working on demo data, signed in as a demo account of the same role.
 * Their data is invented and is not the signed-in user's.
 */
async function signInDemo(user: User): Promise<void> {
  const name = user.role === 'Patient' ? 'patient' : user.role === 'Admin' ? 'admin' : DEMO_DOCTORS[user.specialtyKeys?.[0] ?? ''] ?? 'sara';
  await api.login(`${name}@nabd.test`, DEMO_PASSWORD).catch(() => undefined);
}

const pick = () => (usesServer() ? httpAuth : mockAuth);
const withDemo = async (user: User) => { if (usesServer()) await signInDemo(user); return user; };

/** The backend when VITE_API_BASE_URL is set, otherwise the demo data. */
export const authService: AuthService = {
  me: async () => { const u = await pick().me(); return u && (await withDemo(u)); },
  login: async (email, password, remember) => withDemo(await pick().login(email, password, remember)),
  register: (input) => pick().register(input),
  verifyEmail: async (email, code) => withDemo(await pick().verifyEmail(email, code)),
  resendCode: (email) => pick().resendCode(email),
  requestReset: (email) => pick().requestReset(email),
  resetPassword: (email, code, password) => pick().resetPassword(email, code, password),
  logout: () => pick().logout(),
};

// Every server call takes its token, and a fresh one after a 401, from here.
settings.accessToken = () => session?.token ?? null;
settings.refresh = () => (session ? refresh() : Promise.resolve(false));
