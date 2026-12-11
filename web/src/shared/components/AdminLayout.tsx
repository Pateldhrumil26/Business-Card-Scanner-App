import React from 'react';
import { NavLink, Outlet } from 'react-router-dom';
import {
  Calendar,
  CreditCard,
  Crown,
  Globe,
  LayoutDashboard,
  Receipt,
  Sliders,
  Sparkles,
  User,
  Users,
} from 'lucide-react';

const mainNavItems = [
  { to: '/dashboard', label: 'Dashboard', icon: <LayoutDashboard size={18} /> },
  { to: '/users', label: 'Users', icon: <Users size={18} /> },
  { to: '/cards', label: 'Cards', icon: <CreditCard size={18} /> },
  { to: '/profile', label: 'Profile', icon: <User size={18} /> },
];

const subscriptionNavItems = [
  { to: '/subscriptions', label: 'Subscription Dashboard', icon: <Crown size={18} />, end: true },
  { to: '/subscriptions/plans', label: 'Premium Plans', icon: <Sparkles size={18} /> },
  { to: '/subscriptions/customers', label: 'Customer Subscriptions', icon: <Users size={18} /> },
  { to: '/subscriptions/payments', label: 'Payment History', icon: <Receipt size={18} /> },
  { to: '/subscriptions/features', label: 'Premium Features', icon: <Sliders size={18} /> },
];

const expoNavItems = [
  { to: '/expos/sources', label: 'Expo Websites', icon: <Globe size={18} /> },
  { to: '/expos', label: 'Live India Expos', icon: <Calendar size={18} />, end: true },
];

export const AdminLayout: React.FC = () => {
  return (
    <div className="layout-shell">
      <aside className="sidebar">
        <div style={{ display: 'flex', alignItems: 'center', gap: 10, padding: '4px 8px 20px' }}>
          <img src="/app_logo.png" alt="ScanX" style={{ width: 34, height: 34, borderRadius: 8 }} />
          <div>
            <div style={{ fontWeight: 800, fontSize: 16, lineHeight: 1.1 }}>ScanX</div>
            <div style={{ fontSize: 11.5, color: 'var(--text-secondary)' }}>Admin Panel</div>
          </div>
        </div>

        <nav className="sidebar-nav" style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
          {mainNavItems.map((item) => (
            <NavLink
              key={item.to}
              to={item.to}
              style={({ isActive }) => ({
                display: 'flex',
                alignItems: 'center',
                gap: 10,
                padding: '10px 12px',
                borderRadius: 10,
                textDecoration: 'none',
                background: isActive ? 'rgba(5, 107, 235, 0.1)' : 'transparent',
                color: isActive ? 'var(--brand-blue)' : 'var(--text-secondary)',
                fontWeight: isActive ? 700 : 600,
                fontSize: 14,
                whiteSpace: 'nowrap',
              })}
            >
              {item.icon}
              {item.label}
            </NavLink>
          ))}

          <div
            style={{
              fontSize: 11,
              fontWeight: 700,
              color: 'var(--text-muted)',
              textTransform: 'uppercase',
              letterSpacing: '0.06em',
              padding: '14px 12px 4px',
            }}
          >
            Subscriptions
          </div>

          {subscriptionNavItems.map((item) => (
            <NavLink
              key={item.to}
              to={item.to}
              end={item.end}
              style={({ isActive }) => ({
                display: 'flex',
                alignItems: 'center',
                gap: 10,
                padding: '10px 12px',
                borderRadius: 10,
                textDecoration: 'none',
                background: isActive ? 'rgba(5, 107, 235, 0.1)' : 'transparent',
                color: isActive ? 'var(--brand-blue)' : 'var(--text-secondary)',
                fontWeight: isActive ? 700 : 600,
                fontSize: 13.5,
                whiteSpace: 'nowrap',
              })}
            >
              {item.icon}
              {item.label}
            </NavLink>
          ))}

          <div
            style={{
              fontSize: 11,
              fontWeight: 700,
              color: 'var(--text-muted)',
              textTransform: 'uppercase',
              letterSpacing: '0.06em',
              padding: '14px 12px 4px',
            }}
          >
            Business Expos
          </div>

          {expoNavItems.map((item) => (
            <NavLink
              key={item.to}
              to={item.to}
              end={item.end}
              style={({ isActive }) => ({
                display: 'flex',
                alignItems: 'center',
                gap: 10,
                padding: '10px 12px',
                borderRadius: 10,
                textDecoration: 'none',
                background: isActive ? 'rgba(5, 107, 235, 0.1)' : 'transparent',
                color: isActive ? 'var(--brand-blue)' : 'var(--text-secondary)',
                fontWeight: isActive ? 700 : 600,
                fontSize: 13.5,
                whiteSpace: 'nowrap',
              })}
            >
              {item.icon}
              {item.label}
            </NavLink>
          ))}
        </nav>
      </aside>

      <main className="main-content">
        <Outlet />
      </main>
    </div>
  );
};
