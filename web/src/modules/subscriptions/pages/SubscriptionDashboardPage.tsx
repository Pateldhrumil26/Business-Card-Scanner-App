import React, { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { AppDatePicker } from '../../../shared/components/AppDatePicker';
import { AppSelect } from '../../../shared/components/AppSelect';
import { ErpAnimatedNumber } from '../../../shared/components/ErpMotion';
import {
  CheckCircle2,
  Clock,
  Crown,
  IndianRupee,
  RefreshCw,
  Users,
  XCircle,
} from 'lucide-react';
import { useToast } from '../../../app/ToastContext';
import { fetchSubscriptionDashboardStats } from '../services/subscriptionsApi';
import { SubscriptionDashboardStats } from '../types';

export const SubscriptionDashboardPage: React.FC = () => {
  const navigate = useNavigate();
  const { showToast } = useToast();

  const [stats, setStats] = useState<SubscriptionDashboardStats | null>(null);
  const [loading, setLoading] = useState(true);
  const [fromDate, setFromDate] = useState('');
  const [toDate, setToDate] = useState('');
  const [statusFilter, setStatusFilter] = useState('all');

  const load = async () => {
    setLoading(true);
    try {
      const data = await fetchSubscriptionDashboardStats({
        from: fromDate || undefined,
        to: toDate || undefined,
        status: statusFilter,
      });
      setStats(data);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to load subscription stats.', true);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, [fromDate, toDate, statusFilter]);

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 12 }}>
        <h1 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>Subscription Dashboard</h1>
        <button className="btn btn-outline" onClick={load} disabled={loading}>
          <RefreshCw size={16} /> Refresh
        </button>
      </div>

      {/* Filters */}
      <div className="card" style={{ padding: 14, display: 'flex', flexWrap: 'wrap', gap: 12, alignItems: 'center' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
          <span style={{ fontSize: 13, fontWeight: 600, color: 'var(--text-secondary)' }}>From</span>
          <AppDatePicker style={{ width: 165 }} value={fromDate} onChange={setFromDate} placeholder="From date" />
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
          <span style={{ fontSize: 13, fontWeight: 600, color: 'var(--text-secondary)' }}>To</span>
          <AppDatePicker style={{ width: 165 }} value={toDate} onChange={setToDate} placeholder="To date" />
        </div>
        <AppSelect
          style={{ width: 210 }}
          value={statusFilter}
          onChange={setStatusFilter}
          options={[
            { value: 'all', label: 'All Subscription Status' },
            { value: 'active', label: 'Active' },
            { value: 'expired', label: 'Expired' },
            { value: 'cancelled', label: 'Cancelled' },
            { value: 'pending', label: 'Pending' },
          ]}
        />
        {(fromDate || toDate || statusFilter !== 'all') && (
          <button
            className="btn btn-outline"
            onClick={() => {
              setFromDate('');
              setToDate('');
              setStatusFilter('all');
            }}
          >
            Reset
          </button>
        )}
      </div>

      {/* Metrics Grid */}
      <div
        style={{
          display: 'grid',
          gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))',
          gap: 14,
        }}
      >
        <MetricCard
          icon={<IndianRupee size={20} color="#059669" />}
          iconBg="rgba(16, 185, 129, 0.12)"
          value={loading && !stats ? '...' : <ErpAnimatedNumber value={stats?.totalRevenue ?? 0} prefix="₹" />}
          label="Total Collected Revenue"
          onClick={() => navigate('/subscriptions/payments')}
        />
        <MetricCard
          icon={<Users size={20} color="#2563EB" />}
          iconBg="rgba(37, 99, 235, 0.1)"
          value={loading && !stats ? '...' : <ErpAnimatedNumber value={stats?.totalPremiumCustomers ?? 0} />}
          label="Total Premium Customers"
          onClick={() => navigate('/subscriptions/customers')}
        />
        <MetricCard
          icon={<Crown size={20} color="#056BEB" />}
          iconBg="rgba(5, 107, 235, 0.1)"
          value={loading && !stats ? '...' : <ErpAnimatedNumber value={stats?.activeSubscriptions ?? 0} />}
          label="Active Subscriptions"
          onClick={() => navigate('/subscriptions/customers')}
        />
        <MetricCard
          icon={<Clock size={20} color="#F59E0B" />}
          iconBg="rgba(245, 158, 11, 0.12)"
          value={loading && !stats ? '...' : <ErpAnimatedNumber value={stats?.expiredSubscriptions ?? 0} />}
          label="Expired Subscriptions"
          onClick={() => navigate('/subscriptions/customers')}
        />
        <MetricCard
          icon={<CheckCircle2 size={20} color="#10B981" />}
          iconBg="rgba(16, 185, 129, 0.12)"
          value={loading && !stats ? '...' : <ErpAnimatedNumber value={stats?.successfulPayments ?? 0} />}
          label="Successful Payments"
          onClick={() => navigate('/subscriptions/payments')}
        />
        <MetricCard
          icon={<Clock size={20} color="#64748B" />}
          iconBg="var(--surface-variant)"
          value={loading && !stats ? '...' : <ErpAnimatedNumber value={stats?.pendingPayments ?? 0} />}
          label="Pending Payments"
          onClick={() => navigate('/subscriptions/payments')}
        />
        <MetricCard
          icon={<XCircle size={20} color="#EF4444" />}
          iconBg="rgba(239, 68, 68, 0.12)"
          value={loading && !stats ? '...' : <ErpAnimatedNumber value={stats?.failedPayments ?? 0} />}
          label="Failed Payments"
          onClick={() => navigate('/subscriptions/payments')}
        />
      </div>
    </div>
  );
};

const MetricCard: React.FC<{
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
      <div style={{ fontSize: 25, fontWeight: 800, lineHeight: 1.1 }}>{value}</div>
      <div style={{ fontSize: 13, color: 'var(--text-secondary)', marginTop: 4 }}>{label}</div>
    </div>
  </div>
);
