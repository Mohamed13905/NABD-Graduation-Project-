import { useQuery, useQueryClient } from '@tanstack/react-query';
import { createContext, useContext, type ReactNode } from 'react';
import { Navigate, useLocation } from 'react-router-dom';
import { api, type Role, type User } from '../api';
import { Loading } from '../components/ui';

interface Auth {
  user: User | null;
  refresh: () => Promise<void>;
  logout: () => Promise<void>;
}
const Ctx = createContext<Auth | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const qc = useQueryClient();
  const me = useQuery({ queryKey: ['me'], queryFn: api.me });
  if (me.isPending) return <Loading />;
  const value: Auth = {
    user: me.data ?? null,
    // Clears everything, so nobody sees data loaded for the previous user.
    refresh: () => qc.resetQueries(),
    logout: async () => {
      await api.logout();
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
