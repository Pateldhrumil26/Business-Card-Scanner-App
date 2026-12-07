import React from 'react';
import { Navigate, Outlet } from 'react-router-dom';
import { useAuth } from '../app/AuthContext';

export const ProtectedRoute: React.FC = () => {
  const { admin, checkingAuth } = useAuth();

  if (checkingAuth) {
    return (
      <div
        style={{
          minHeight: '100vh',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          background: 'var(--primary)',
          color: '#fff',
          fontSize: 16,
          fontWeight: 700,
        }}
      >
        Loading ScanX Admin Panel...
      </div>
    );
  }

  if (!admin) {
    return <Navigate to="/login" replace />;
  }

  return <Outlet />;
};

export const PublicOnlyRoute: React.FC = () => {
  const { admin, checkingAuth } = useAuth();

  if (checkingAuth) {
    return null;
  }

  if (admin) {
    return <Navigate to="/dashboard" replace />;
  }

  return <Outlet />;
};
