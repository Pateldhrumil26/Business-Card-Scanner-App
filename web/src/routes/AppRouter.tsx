import React from 'react';
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { LoginPage } from '../modules/auth/pages/LoginPage';
import { PublicSharePage } from '../modules/share/PublicSharePage';
import { ScannedCardsPage } from '../modules/cards/pages/ScannedCardsPage';
import { DashboardPage } from '../modules/dashboard/pages/DashboardPage';
import { ProfilePage } from '../modules/profile/pages/ProfilePage';
import { CustomerSubscriptionsPage } from '../modules/subscriptions/pages/CustomerSubscriptionsPage';
import { PaymentHistoryPage } from '../modules/subscriptions/pages/PaymentHistoryPage';
import { PremiumFeaturesPage } from '../modules/subscriptions/pages/PremiumFeaturesPage';
import { PremiumPlansPage } from '../modules/subscriptions/pages/PremiumPlansPage';
import { SubscriptionDashboardPage } from '../modules/subscriptions/pages/SubscriptionDashboardPage';
import { ExpoSourcesPage } from '../modules/expos/pages/ExpoSourcesPage';
import { ExposPage } from '../modules/expos/pages/ExposPage';
import { UserDetailsPage } from '../modules/users/pages/UserDetailsPage';
import { UsersPage } from '../modules/users/pages/UsersPage';
import { AdminLayout } from '../shared/components/AdminLayout';
import { ProtectedRoute, PublicOnlyRoute } from './ProtectedRoute';

export const AppRouter: React.FC = () => {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/share/:token" element={<PublicSharePage />} />
        <Route element={<PublicOnlyRoute />}>
          <Route path="/login" element={<LoginPage />} />
        </Route>

        <Route element={<ProtectedRoute />}>
          <Route element={<AdminLayout />}>
            <Route path="/dashboard" element={<DashboardPage />} />
            <Route path="/users" element={<UsersPage />} />
            <Route path="/users/:userId" element={<UserDetailsPage />} />
            <Route path="/cards" element={<ScannedCardsPage />} />
            <Route path="/profile" element={<ProfilePage />} />

            <Route path="/subscriptions" element={<SubscriptionDashboardPage />} />
            <Route path="/subscriptions/plans" element={<PremiumPlansPage />} />
            <Route path="/subscriptions/customers" element={<CustomerSubscriptionsPage />} />
            <Route path="/subscriptions/payments" element={<PaymentHistoryPage />} />
            <Route path="/subscriptions/features" element={<PremiumFeaturesPage />} />

            <Route path="/expos" element={<ExposPage />} />
            <Route path="/expos/sources" element={<ExpoSourcesPage />} />
          </Route>
        </Route>

        <Route path="/" element={<Navigate to="/dashboard" replace />} />
        <Route path="*" element={<Navigate to="/dashboard" replace />} />
      </Routes>
    </BrowserRouter>
  );
};
