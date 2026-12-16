import React, { useEffect, useState } from 'react';
import { RefreshCw, Search } from 'lucide-react';
import { useToast } from '../../../app/ToastContext';
import { AppDatePicker } from '../../../shared/components/AppDatePicker';
import { AppSelect } from '../../../shared/components/AppSelect';
import { ErpPagination } from '../../../shared/components/ErpTableControls';
import { SkeletonTableRows } from '../../../shared/components/SkeletonLoader';
import { formatDateTime } from '../../../shared/utils/exportExcel';
import { fetchPaymentHistory, fetchSubscriptionPlans } from '../services/subscriptionsApi';
import { PaymentRecord, SubscriptionPlan } from '../types';

const PAGE_SIZE = 10;

export const PaymentHistoryPage: React.FC = () => {
  const { showToast } = useToast();
  const [payments, setPayments] = useState<PaymentRecord[]>([]);
  const [plans, setPlans] = useState<SubscriptionPlan[]>([]);
  const [loading, setLoading] = useState(true);

  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('all');
  const [planFilter, setPlanFilter] = useState('all');
  const [dateFilter, setDateFilter] = useState('');
  const [page, setPage] = useState(1);
  const [selectedPayment, setSelectedPayment] = useState<PaymentRecord | null>(null);

  useEffect(() => {
    setPage(1);
  }, [search, statusFilter, planFilter, dateFilter]);

  const load = async () => {
    setLoading(true);
    try {
      const [payData, planData] = await Promise.all([
        fetchPaymentHistory(),
        fetchSubscriptionPlans(),
      ]);
      setPayments(payData);
      setPlans(planData);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to load payment history.', true);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, []);

  const filtered = payments.filter((p) => {
    if (statusFilter !== 'all' && p.status !== statusFilter) return false;
    if (planFilter !== 'all' && p.planId !== planFilter) return false;
    if (dateFilter) {
      const localDate = new Date(p.createdAt).toLocaleDateString('en-CA');
      if (localDate !== dateFilter) return false;
    }

    const q = search.trim().toLowerCase();
    if (!q) return true;
    return (
      p.customerName.toLowerCase().includes(q) ||
      p.email.toLowerCase().includes(q) ||
      p.razorpayPaymentId.toLowerCase().includes(q) ||
      p.razorpayOrderId.toLowerCase().includes(q)
    );
  });

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 12 }}>
        <h1 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>Payment History ({filtered.length})</h1>
        <button className="btn btn-outline" onClick={load} disabled={loading}>
          <RefreshCw size={16} /> Refresh
        </button>
      </div>

      {/* Filters */}
      <div className="card" style={{ padding: 14, display: 'flex', flexWrap: 'wrap', gap: 12, alignItems: 'center' }}>
        <div style={{ flex: '1 1 240px', position: 'relative' }}>
          <Search
            size={16}
            color="var(--text-muted)"
            style={{ position: 'absolute', left: 12, top: '50%', transform: 'translateY(-50%)' }}
          />
          <input
            className="input"
            style={{ paddingLeft: 36 }}
            placeholder="Search customer, email, payment ID, or order ID..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
          />
        </div>
        <AppSelect
          style={{ width: 155 }}
          value={statusFilter}
          onChange={setStatusFilter}
          options={[
            { value: 'all', label: 'All Statuses' },
            { value: 'paid', label: 'Paid' },
            { value: 'created', label: 'Created' },
            { value: 'pending', label: 'Pending' },
            { value: 'failed', label: 'Failed' },
            { value: 'refunded', label: 'Refunded' },
          ]}
        />
        <AppSelect
          style={{ width: 175 }}
          value={planFilter}
          onChange={setPlanFilter}
          options={[
            { value: 'all', label: 'All Plans' },
            ...plans.map((pl) => ({ value: pl.id, label: pl.name })),
          ]}
        />
        <AppDatePicker style={{ width: 165 }} value={dateFilter} onChange={setDateFilter} placeholder="Filter date" />
      </div>

      <div className="card" style={{ overflowX: 'auto' }}>
        <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13 }}>
          <thead>
            <tr style={{ borderBottom: '1px solid var(--border)', textAlign: 'left', color: 'var(--text-secondary)' }}>
              <th style={{ padding: '12px 14px' }}>Customer</th>
              <th style={{ padding: '12px 14px' }}>Plan</th>
              <th style={{ padding: '12px 14px' }}>Payment ID</th>
              <th style={{ padding: '12px 14px' }}>Order ID</th>
              <th style={{ padding: '12px 14px' }}>Amount</th>
              <th style={{ padding: '12px 14px' }}>Method</th>
              <th style={{ padding: '12px 14px' }}>Date</th>
              <th style={{ padding: '12px 14px' }}>Status</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <SkeletonTableRows rows={5} cols={8} />
            ) : filtered.length === 0 ? (
              <tr>
                <td colSpan={8} style={{ padding: 28, textAlign: 'center', color: 'var(--text-secondary)' }}>
                  No payments match your filters.
                </td>
              </tr>
            ) : (
              filtered.slice((Math.min(page, Math.max(1, Math.ceil(filtered.length / PAGE_SIZE))) - 1) * PAGE_SIZE, Math.min(page, Math.max(1, Math.ceil(filtered.length / PAGE_SIZE))) * PAGE_SIZE).map((p) => (
                <tr
                  key={p.id}
                  onClick={() => setSelectedPayment(p)}
                  style={{ borderBottom: '1px solid var(--border-light)', cursor: 'pointer' }}
                >
                  <td style={{ padding: '12px 14px' }}>
                    <div style={{ fontWeight: 700 }}>{p.customerName}</div>
                    <div style={{ fontSize: 12, color: 'var(--text-secondary)' }}>{p.email}</div>
                  </td>
                  <td style={{ padding: '12px 14px', fontWeight: 600 }}>{p.planName || '—'}</td>
                  <td style={{ padding: '12px 14px', fontFamily: 'monospace', fontSize: 12 }}>
                    {p.razorpayPaymentId || '—'}
                  </td>
                  <td style={{ padding: '12px 14px', fontFamily: 'monospace', fontSize: 12 }}>
                    {p.razorpayOrderId}
                  </td>
                  <td style={{ padding: '12px 14px', fontWeight: 700 }}>₹{p.amount}</td>
                  <td style={{ padding: '12px 14px', textTransform: 'uppercase', fontSize: 12 }}>
                    {p.paymentMethod || '—'}
                  </td>
                  <td style={{ padding: '12px 14px' }}>{formatDateTime(p.paidAt || p.createdAt)}</td>
                  <td style={{ padding: '12px 14px' }}>
                    <span
                      className={`badge ${
                        p.status === 'paid'
                          ? 'badge-success'
                          : p.status === 'failed' || p.status === 'refunded'
                          ? 'badge-error'
                          : 'badge-neutral'
                      }`}
                    >
                      {p.status}
                    </span>
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>

        <ErpPagination
          totalItems={filtered.length}
          pageSize={PAGE_SIZE}
          currentPage={Math.min(page, Math.max(1, Math.ceil(filtered.length / PAGE_SIZE)))}
          onPageChange={setPage}
          itemLabel="payments"
        />
      </div>

      {selectedPayment && (
        <div className="modal-backdrop" onClick={() => setSelectedPayment(null)}>
          <div className="modal-panel" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ margin: '0 0 12px', fontSize: 18 }}>Payment Details</h3>
            <div style={{ display: 'flex', flexDirection: 'column', gap: 8, fontSize: 13 }}>
              <div><strong>Customer:</strong> {selectedPayment.customerName} ({selectedPayment.email})</div>
              <div><strong>Plan:</strong> {selectedPayment.planName} ({selectedPayment.billingCycle})</div>
              <div><strong>Amount:</strong> ₹{selectedPayment.amount} {selectedPayment.currency}</div>
              <div><strong>Status:</strong> {selectedPayment.status}</div>
              <div><strong>Order ID:</strong> {selectedPayment.razorpayOrderId}</div>
              <div><strong>Payment ID:</strong> {selectedPayment.razorpayPaymentId || '—'}</div>
              <div><strong>Method:</strong> {selectedPayment.paymentMethod || '—'}</div>
              <div><strong>Created:</strong> {formatDateTime(selectedPayment.createdAt)}</div>
              {selectedPayment.paidAt && <div><strong>Paid At:</strong> {formatDateTime(selectedPayment.paidAt)}</div>}
            </div>
            <div style={{ display: 'flex', justifyContent: 'flex-end', marginTop: 16 }}>
              <button className="btn btn-outline" onClick={() => setSelectedPayment(null)}>
                Close
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
