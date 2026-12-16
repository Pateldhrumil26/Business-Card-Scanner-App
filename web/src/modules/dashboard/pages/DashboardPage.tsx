import React, { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { ChevronRight, Contact, CreditCard, RefreshCw, ShieldCheck, Users } from 'lucide-react';
import { useToast } from '../../../app/ToastContext';
import { ErpAnimatedNumber } from '../../../shared/components/ErpMotion';
import { AdminDashboardStats } from '../../../shared/types/admin';
import { formatDateTime } from '../../../shared/utils/exportExcel';
import { fetchDashboardStats } from '../services/dashboardApi';

export const DashboardPage: React.FC = () => {
  const navigate = useNavigate();
  const { showToast } = useToast();
  const [stats, setStats] = useState<AdminDashboardStats | null>(null);
  const [loading, setLoading] = useState(true);

  const loadStats = async () => {
    setLoading(true);
    try {
      const data = await fetchDashboardStats();
      setStats(data);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to load dashboard.', true);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadStats();
  }, []);

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 20 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
        <h1 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>Admin Dashboard</h1>
        <button className="btn btn-outline" onClick={loadStats} disabled={loading}>
          <RefreshCw size={16} />
          Refresh
        </button>
      </div>

      {/* System Administration Hero Banner with hero_bg.png */}
      <div
        style={{
          position: 'relative',
          overflow: 'hidden',
          borderRadius: 16,
          padding: '28px 32px',
          minHeight: 156,
          background: 'linear-gradient(115deg, #020D22 0%, #062152 55%, #031538 100%)',
          display: 'flex',
          alignItems: 'center',
          gap: 16,
          boxShadow: '0 8px 24px rgba(15, 23, 42, 0.14)',
        }}
      >
        <img
          src="/hero_bg.png"
          alt=""
          style={{
            position: 'absolute',
            top: 0,
            right: 0,
            height: '100%',
            width: 'auto',
            pointerEvents: 'none',
            WebkitMaskImage: 'linear-gradient(90deg, transparent 0%, black 35%)',
            maskImage: 'linear-gradient(90deg, transparent 0%, black 35%)',
          }}
        />
        <div
          style={{
            position: 'relative',
            zIndex: 1,
            padding: 12,
            borderRadius: 12,
            background: 'rgba(255, 255, 255, 0.14)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <ShieldCheck size={28} color="#FFFFFF" />
        </div>
        <div style={{ position: 'relative', zIndex: 1, color: '#FFFFFF', fontSize: 21, fontWeight: 800 }}>
          System Administration
        </div>
      </div>

      {/* Platform Statistics */}
      <div>
        <h2 style={{ margin: '0 0 12px', fontSize: 16, fontWeight: 700 }}>Platform Statistics</h2>
        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fit, minmax(210px, 1fr))',
            gap: 14,
          }}
        >
          <StatTile
            icon={<Users size={20} color="#2563EB" />}
            iconBg="rgba(37, 99, 235, 0.1)"
            value={loading && !stats ? '...' : <ErpAnimatedNumber value={stats?.totalUsers ?? 0} />}
            label="Total Users"
            onClick={() => navigate('/users')}
          />
          <StatTile
            icon={<ShieldCheck size={20} color="#10B981" />}
            iconBg="rgba(16, 185, 129, 0.12)"
            value={loading && !stats ? '...' : <ErpAnimatedNumber value={stats?.activeUsers ?? 0} />}
            label="Active Users"
            onClick={() => navigate('/users')}
          />
          <StatTile
            icon={<CreditCard size={20} color="#0F172A" />}
            iconBg="rgba(15, 23, 42, 0.08)"
            value={loading && !stats ? '...' : <ErpAnimatedNumber value={stats?.totalScannedCards ?? 0} />}
            label="Scanned Cards"
            onClick={() => navigate('/cards')}
          />
          <StatTile
            icon={<Contact size={20} color="#056BEB" />}
            iconBg="rgba(5, 107, 235, 0.1)"
            value={loading && !stats ? '...' : <ErpAnimatedNumber value={stats?.totalContacts ?? 0} />}
            label="Total Contacts"
            onClick={() => navigate('/cards')}
          />
        </div>
      </div>

      {/* Recent User Activity */}
      <div>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 12 }}>
          <h2 style={{ margin: 0, fontSize: 16, fontWeight: 700 }}>Recent User Activity</h2>
          <button
            onClick={() => navigate('/users')}
            style={{
              background: 'none',
              border: 'none',
              color: 'var(--brand-blue)',
              fontWeight: 600,
              fontSize: 13,
            }}
          >
            View All Users
          </button>
        </div>

        <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
          {(stats?.recentActivity ?? []).length === 0 ? (
            <div className="card" style={{ padding: 24, textAlign: 'center', color: 'var(--text-secondary)' }}>
              {loading ? 'Loading activity...' : 'No recent user activity.'}
            </div>
          ) : (
            stats?.recentActivity.map((u) => (
              <div
                key={u.id}
                className="card"
                onClick={() => navigate(`/users/${u.id}`)}
                style={{
                  padding: '14px 18px',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  cursor: 'pointer',
                  gap: 12,
                }}
              >
                <div style={{ display: 'flex', alignItems: 'center', gap: 14, minWidth: 0 }}>
                  <div
                    style={{
                      width: 40,
                      height: 40,
                      borderRadius: '50%',
                      background: 'var(--surface-variant)',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      fontWeight: 700,
                      color: 'var(--primary)',
                      flexShrink: 0,
                    }}
                  >
                    {(u.name || u.email || 'U').charAt(0).toUpperCase()}
                  </div>
                  <div style={{ minWidth: 0 }}>
                    <div style={{ fontWeight: 700, fontSize: 15 }}>{u.name || 'User'}</div>
                    <div style={{ fontSize: 13, color: 'var(--text-secondary)' }}>{u.email}</div>
                    <div style={{ fontSize: 12, color: 'var(--text-muted)', marginTop: 2 }}>
                      <span style={{ color: 'var(--brand-blue)', fontWeight: 600 }}>{u.totalCards} cards</span>
                      {' · '}
                      Active {formatDateTime(u.lastActiveAt)}
                    </div>
                  </div>
                </div>
                <div style={{ display: 'flex', alignItems: 'center', gap: 10, flexShrink: 0 }}>
                  <span className={`badge ${u.isActive ? 'badge-success' : 'badge-error'}`}>
                    {u.isActive ? 'Active' : 'Inactive'}
                  </span>
                  <ChevronRight size={18} color="var(--text-muted)" />
                </div>
              </div>
            ))
          )}
        </div>
      </div>
    </div>
  );
};

const StatTile: React.FC<{
  icon: React.ReactNode;
  iconBg: string;
  value: React.ReactNode;
  label: string;
  onClick: () => void;
}> = ({ icon, iconBg, value, label, onClick }) => (
  <div
    className="card"
    onClick={onClick}
    style={{ padding: 18, cursor: 'pointer', display: 'flex', flexDirection: 'column', gap: 12 }}
  >
    <div
      style={{
        width: 40,
        height: 40,
        borderRadius: 10,
        background: iconBg,
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
      }}
    >
      {icon}
    </div>
    <div>
      <div style={{ fontSize: 26, fontWeight: 800, lineHeight: 1.1 }}>{value}</div>
      <div style={{ fontSize: 13, color: 'var(--text-secondary)', marginTop: 4 }}>{label}</div>
    </div>
  </div>
);
