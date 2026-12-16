import React, { useMemo, useState } from 'react';
import { NavLink, Outlet, useLocation, useNavigate } from 'react-router-dom';
import {
  Calendar,
  CreditCard,
  Crown,
  Globe,
  LayoutDashboard,
  Menu,
  Receipt,
  Search,
  Sparkles,
  User,
  Users,
} from 'lucide-react';

interface NavItem {
  to: string;
  label: string;
  icon: React.ReactNode;
  end?: boolean;
  section: string;
}

const navItems: NavItem[] = [
  { to: '/dashboard', label: 'Dashboard', icon: <LayoutDashboard size={17} />, section: 'Main' },
  { to: '/users', label: 'Users', icon: <Users size={17} />, section: 'Main' },
  { to: '/cards', label: 'Cards', icon: <CreditCard size={17} />, section: 'Main' },
  { to: '/profile', label: 'Profile', icon: <User size={17} />, section: 'Main' },
  { to: '/subscriptions', label: 'Subscription Dashboard', icon: <Crown size={17} />, end: true, section: 'Subscriptions' },
  { to: '/subscriptions/plans', label: 'Plans & Features', icon: <Sparkles size={17} />, section: 'Subscriptions' },
  { to: '/subscriptions/customers', label: 'Customer Subscriptions', icon: <Users size={17} />, section: 'Subscriptions' },
  { to: '/subscriptions/payments', label: 'Payment History', icon: <Receipt size={17} />, section: 'Subscriptions' },
  { to: '/expos/sources', label: 'Expo Websites', icon: <Globe size={17} />, section: 'Business Expos' },
  { to: '/expos', label: 'Live India Expos', icon: <Calendar size={17} />, end: true, section: 'Business Expos' },
];

export const AdminLayout: React.FC = () => {
  const navigate = useNavigate();
  const location = useLocation();
  const [collapsed, setCollapsed] = useState(false);
  const [navSearch, setNavSearch] = useState('');
  const [commandSearch, setCommandSearch] = useState('');
  const [commandOpen, setCommandOpen] = useState(false);

  const filteredNav = useMemo(() => {
    const q = navSearch.trim().toLowerCase();
    if (!q) return navItems;
    return navItems.filter((item) => item.label.toLowerCase().includes(q));
  }, [navSearch]);

  const commandResults = useMemo(() => {
    const q = commandSearch.trim().toLowerCase();
    if (!q) return navItems;
    return navItems.filter(
      (item) =>
        item.label.toLowerCase().includes(q) ||
        item.section.toLowerCase().includes(q),
    );
  }, [commandSearch]);

  const sections = ['Main', 'Subscriptions', 'Business Expos'];

  return (
    <div className="layout-shell">
      <aside className={`sidebar ${collapsed ? 'collapsed' : ''}`}>
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: collapsed ? 'center' : 'flex-start',
            gap: 10,
            padding: '4px 6px 14px',
            borderBottom: '1px solid rgba(255,255,255,0.08)',
            marginBottom: 12,
          }}
        >
          <img src="/app_logo.png" alt="ScanX" style={{ width: 32, height: 32, borderRadius: 8, flexShrink: 0 }} />
          {!collapsed && (
            <div>
              <div style={{ fontWeight: 800, fontSize: 15.5, lineHeight: 1.1, color: '#FFFFFF' }}>ScanX</div>
              <div style={{ fontSize: 11, color: '#94A3B8' }}>Admin ERP Panel</div>
            </div>
          )}
        </div>

        {!collapsed && (
          <div style={{ position: 'relative', marginBottom: 12 }}>
            <Search
              size={14}
              color="#64748B"
              style={{ position: 'absolute', left: 10, top: '50%', transform: 'translateY(-50%)' }}
            />
            <input
              value={navSearch}
              onChange={(e) => setNavSearch(e.target.value)}
              placeholder="Search navigation..."
              style={{
                width: '100%',
                padding: '7px 10px 7px 30px',
                borderRadius: 8,
                border: '1px solid #293548',
                background: '#0F172A',
                color: '#E2E8F0',
                fontSize: 12.5,
                outline: 'none',
              }}
            />
          </div>
        )}

        <nav className="sidebar-nav" style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
          {sections.map((sec) => {
            const items = filteredNav.filter((i) => i.section === sec);
            if (items.length === 0) return null;
            return (
              <React.Fragment key={sec}>
                {!collapsed && sec !== 'Main' && (
                  <div
                    style={{
                      fontSize: 10.5,
                      fontWeight: 700,
                      color: '#64748B',
                      textTransform: 'uppercase',
                      letterSpacing: '0.07em',
                      padding: '12px 10px 4px',
                    }}
                  >
                    {sec}
                  </div>
                )}
                {items.map((item) => (
                  <NavLink
                    key={item.to}
                    to={item.to}
                    end={item.end}
                    title={item.label}
                    style={({ isActive }) => ({
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: collapsed ? 'center' : 'flex-start',
                      gap: 10,
                      padding: collapsed ? '10px' : '9px 11px',
                      borderRadius: 9,
                      textDecoration: 'none',
                      background: isActive ? 'rgba(59, 130, 246, 0.18)' : 'transparent',
                      color: isActive ? '#60A5FA' : '#CBD5E1',
                      fontWeight: isActive ? 700 : 500,
                      fontSize: 13.5,
                      whiteSpace: 'nowrap',
                    })}
                  >
                    {item.icon}
                    {!collapsed && <span>{item.label}</span>}
                  </NavLink>
                ))}
              </React.Fragment>
            );
          })}
        </nav>
      </aside>

      <div className="erp-workspace">
        <header className="erp-topbar">
          <button
            type="button"
            className="btn btn-outline"
            style={{ padding: '7px 9px', borderRadius: 9 }}
            title={collapsed ? 'Expand sidebar' : 'Collapse sidebar'}
            onClick={() => setCollapsed((c) => !c)}
          >
            <Menu size={17} />
          </button>

          <div style={{ flex: '1 1 280px', maxWidth: 440, position: 'relative' }}>
            <Search
              size={15}
              color="var(--text-muted)"
              style={{ position: 'absolute', left: 12, top: '50%', transform: 'translateY(-50%)' }}
            />
            <input
              className="input"
              style={{ paddingLeft: 35, height: 38, fontSize: 13, background: '#F8FAFC' }}
              placeholder="Search pages or jump to..."
              value={commandSearch}
              onFocus={() => setCommandOpen(true)}
              onBlur={() => setTimeout(() => setCommandOpen(false), 160)}
              onChange={(e) => {
                setCommandSearch(e.target.value);
                setCommandOpen(true);
              }}
            />
            {commandOpen && commandResults.length > 0 && (
              <div
                style={{
                  position: 'absolute',
                  top: 'calc(100% + 6px)',
                  left: 0,
                  right: 0,
                  background: '#FFFFFF',
                  border: '1px solid var(--border)',
                  borderRadius: 12,
                  boxShadow: '0 14px 32px rgba(15, 23, 42, 0.14)',
                  padding: 6,
                  zIndex: 80,
                  maxHeight: 280,
                  overflowY: 'auto',
                }}
              >
                {commandResults.map((r) => (
                  <button
                    key={r.to}
                    type="button"
                    onMouseDown={() => {
                      navigate(r.to);
                      setCommandSearch('');
                      setCommandOpen(false);
                    }}
                    style={{
                      width: '100%',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      padding: '8px 10px',
                      border: 'none',
                      borderRadius: 8,
                      background: 'transparent',
                      cursor: 'pointer',
                      textAlign: 'left',
                      fontSize: 13,
                      color: 'var(--text-primary)',
                    }}
                  >
                    <span style={{ display: 'inline-flex', alignItems: 'center', gap: 8, fontWeight: 600 }}>
                      {r.icon} {r.label}
                    </span>
                    <span style={{ fontSize: 11, color: 'var(--text-muted)' }}>{r.section}</span>
                  </button>
                ))}
              </div>
            )}
          </div>

          <button
            type="button"
            onClick={() => navigate('/profile')}
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: 10,
              background: 'transparent',
              border: 'none',
              cursor: 'pointer',
              padding: '4px 6px',
              borderRadius: 10,
            }}
          >
            <div
              style={{
                width: 34,
                height: 34,
                borderRadius: '50%',
                background: 'var(--brand-blue)',
                color: '#FFFFFF',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                fontWeight: 800,
                fontSize: 13,
              }}
            >
              A
            </div>
            <div style={{ textAlign: 'left', lineHeight: 1.2 }}>
              <div style={{ fontSize: 13, fontWeight: 700, color: 'var(--text-primary)' }}>Admin</div>
              <div style={{ fontSize: 11, color: 'var(--text-muted)' }}>ScanX</div>
            </div>
          </button>
        </header>

        <main className="main-content">
          <div key={location.pathname} className="erp-page-enter">
            <Outlet />
          </div>
        </main>
      </div>
    </div>
  );
};
