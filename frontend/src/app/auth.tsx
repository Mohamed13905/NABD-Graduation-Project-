import { useQuery, useQueryClient } from '@tanstack/react-query';
import { createContext, useContext, useEffect, useRef, type ReactNode } from 'react';
import { Navigate, useLocation } from 'react-router-dom';
import type { Role, User } from '../api';
import { Loading } from '../components/ui';
import { authService, onSessionEnded } from '../services/authService';
import { resetLive } from '../services/signalrService';

interface Auth {
  user: User | null;
  refresh: () => Promise<void>;
  logout: () => Promise<void>;
}
const Ctx = createContext<Auth | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const qc = useQueryClient();
  const me = useQuery({ queryKey: ['me'], queryFn: authService.me, staleTime: Infinity });
  // A session that ends by itself, such as an expired sign-in, shows the signed-out app at once.
  useEffect(() => onSessionEnded(() => void qc.resetQueries()), [qc]);
  // Live connections keep the identity they started with, so a different user connects again.
  const userId = me.data?.id ?? null;
  const shown = useRef(userId);
  useEffect(() => {
    if (shown.current !== userId) resetLive();
    shown.current = userId;
  }, [userId]);
  if (me.isPending) return <Loading />;
  const value: Auth = {
    user: me.data ?? null,
    // Clears everything, so nobody sees data loaded for the previous user.
    refresh: () => qc.resetQueries(),
    logout: async () => {
      await authService.logout();
      await qc.resetQueries();
    },
  };
  return <Ctx.Provider value={value}>{children}</Ctx.Provider>;
}

export function useAuth(): Auth {
  const v = useContext(Ctx);
  if (!v) throw new Error('useAuth needs AuthProvider');
  return v;
}

export const homeFor = (role?: Role) => (role === 'Doctor' ? '/doctor' : role === 'Admin' ? '/admin' : '/');

/** Hides screens from other roles. The server must check access as well. */
export function RequireRole({ role, children }: { role: Role; children: ReactNode }) {
  const { user } = useAuth();
  const loc = useLocation();
  if (!user) return <Navigate to="/login" replace state={{ from: loc.pathname + loc.search }} />;
  if (user.role !== role) return <Navigate to={homeFor(user.role)} replace />;
  return children;
}
