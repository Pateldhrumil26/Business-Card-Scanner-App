import React from 'react';
import { AppRouter } from '../routes/AppRouter';
import { AuthProvider } from './AuthContext';
import { ToastProvider } from './ToastContext';

export const App: React.FC = () => {
  return (
    <ToastProvider>
      <AuthProvider>
        <AppRouter />
      </AuthProvider>
    </ToastProvider>
  );
};
