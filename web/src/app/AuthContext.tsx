import React, { createContext, useCallback, useContext, useEffect, useState } from 'react';
import { supabase } from '../shared/lib/supabase';

export interface AdminSession {
  id: string;
  name: string;
  email: string;
  mobile: string;
}

interface AuthContextValue {
  admin: AdminSession | null;
  checkingAuth: boolean;
  refreshSession: () => Promise<void>;
  logout: () => Promise<void>;
}

const AuthContext = createContext<AuthContextValue | null>(null);

export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [checkingAuth, setCheckingAuth] = useState(true);
  const [admin, setAdmin] = useState<AdminSession | null>(null);

  const refreshSession = useCallback(async () => {
    setCheckingAuth(true);
    try {
      const { data } = await supabase.auth.getUser();
      const user = data.user;
      if (!user) {
        setAdmin(null);
        return;
      }

      const { data: profile } = await supabase
        .from('profiles')
        .select('name, email, mobile, role, is_active')
        .eq('id', user.id)
        .maybeSingle();

      if (!profile || profile.role !== 'admin' || !profile.is_active) {
        await supabase.auth.signOut();
        setAdmin(null);
        return;
      }

      setAdmin({
        id: user.id,
        name: String(profile.name ?? 'Admin'),
        email: String(profile.email ?? user.email ?? ''),
        mobile: String(profile.mobile ?? ''),
      });
    } catch {
      setAdmin(null);
    } finally {
      setCheckingAuth(false);
    }
  }, []);

  useEffect(() => {
    refreshSession();
  }, [refreshSession]);

  const logout = useCallback(async () => {
    await supabase.auth.signOut();
    setAdmin(null);
  }, []);

  return (
    <AuthContext.Provider value={{ admin, checkingAuth, refreshSession, logout }}>
      {children}
    </AuthContext.Provider>
  );
};

export function useAuth(): AuthContextValue {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used within AuthProvider');
  return ctx;
}
