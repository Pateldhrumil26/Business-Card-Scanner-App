import React, { useEffect, useState } from 'react';
import { CalendarPlus, Gift, History, MoreVertical, RefreshCw, Search, ShieldOff, ArrowRightLeft } from 'lucide-react';
import { useToast } from '../../../app/ToastContext';
import { AppSelect } from '../../../shared/components/AppSelect';
import { SkeletonTableRows } from '../../../shared/components/SkeletonLoader';
import { AdminUserSummary } from '../../../shared/types/admin';
import { formatDateShort, formatDateTime } from '../../../shared/utils/exportExcel';
import { fetchAllUsersDropdown } from '../../users/services/usersApi';
import {
  adminManageSubscription,
  fetchCustomerSubscriptions,
  fetchSubscriptionPlans,
  fetchUserSubscriptionTimeline,
} from '../services/subscriptionsApi';
import {
  BillingAuditLog,
  CustomerSubscriptionRow,
  PaymentRecord,
  SubscriptionPlan,
} from '../types';

export const CustomerSubscriptionsPage: React.FC = () => {
  const { showToast } = useToast();
  const [rows, setRows] = useState<CustomerSubscriptionRow[]>([]);
  const [plans, setPlans] = useState<SubscriptionPlan[]>([]);
  const [allUsers, setAllUsers] = useState<AdminUserSummary[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('all');
  const [openMenuId, setOpenMenuId] = useState<string | null>(null);

  useEffect(() => {
    if (!openMenuId) return;
    const close = () => setOpenMenuId(null);
    document.addEventListener('mousedown', close);
    return () => document.removeEventListener('mousedown', close);
  }, [openMenuId]);

  // Action modal state
  const [actionType, setActionType] = useState<'extend' | 'comp' | 'change' | 'revoke' | null>(null);
  const [targetRow, setTargetRow] = useState<CustomerSubscriptionRow | null>(null);
  const [selectedUserId, setSelectedUserId] = useState('');
  const [selectedPlanId, setSelectedPlanId] = useState('');
  const [cycle, setCycle] = useState<'monthly' | 'annual'>('monthly');
  const [reason, setReason] = useState('');
  const [mutating, setMutating] = useState(false);

  // Timeline / Details modal
  const [timelineUser, setTimelineUser] = useState<{ name: string; email: string } | null>(null);
  const [timelineLogs, setTimelineLogs] = useState<BillingAuditLog[]>([]);
  const [timelinePayments, setTimelinePayments] = useState<PaymentRecord[]>([]);

  const load = async () => {
    setLoading(true);
    try {
      const [subsData, plansData, usersData] = await Promise.all([
        fetchCustomerSubscriptions(),
        fetchSubscriptionPlans(),
        fetchAllUsersDropdown(),
      ]);
      setRows(subsData);
      setPlans(plansData);
      setAllUsers(usersData);
      if (plansData.length > 0 && !selectedPlanId) {
        setSelectedPlanId(plansData[0].id);
      }
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to load subscriptions.', true);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, []);

  const filteredRows = rows.filter((r) => {
    if (statusFilter !== 'all' && r.subscriptionStatus !== statusFilter) return false;
    const q = search.trim().toLowerCase();
    if (!q) return true;
    return (
      r.customerName.toLowerCase().includes(q) ||
      r.email.toLowerCase().includes(q) ||
      r.mobile.toLowerCase().includes(q) ||
      r.currentPlan.toLowerCase().includes(q)
    );
  });

  const openTimeline = async (row: CustomerSubscriptionRow) => {
    try {
      const data = await fetchUserSubscriptionTimeline(row.userId);
      setTimelineLogs(data.auditLogs);
      setTimelinePayments(data.payments);
      setTimelineUser({ name: row.customerName, email: row.email });
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to load timeline.', true);
    }
  };

  const handleActionSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!reason.trim()) {
      showToast('Please enter a reason for audit logging.', true);
      return;
    }

    setMutating(true);
    try {
      if (actionType === 'extend' && targetRow) {
        await adminManageSubscription({
          action: 'extend_subscription',
          userId: targetRow.userId,
          cycle,
          reason,
        });
        showToast('Subscription extended successfully.');
      } else if (actionType === 'comp') {
        const uid = targetRow?.userId || selectedUserId;
        if (!uid || !selectedPlanId) throw new Error('Select user and plan.');
        await adminManageSubscription({
          action: 'assign_complimentary',
          userId: uid,
          planId: selectedPlanId,
          cycle,
          reason,
        });
        showToast('Complimentary premium assigned.');
      } else if (actionType === 'change' && targetRow) {
        await adminManageSubscription({
          action: 'change_plan',
          userId: targetRow.userId,
          planId: selectedPlanId,
          reason,
        });
        showToast('Subscription plan changed.');
      } else if (actionType === 'revoke' && targetRow) {
        await adminManageSubscription({
          action: 'revoke_manual',
          userId: targetRow.userId,
          reason,
        });
        showToast('Manual premium access revoked.');
      }

      setActionType(null);
      setTargetRow(null);
      setReason('');
      await load();
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Action failed.', true);
    } finally {
      setMutating(false);
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 12 }}>
        <h1 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>Customer Subscriptions ({filteredRows.length})</h1>
        <div style={{ display: 'flex', gap: 10 }}>
          <button
            className="btn btn-primary"
            onClick={() => {
              setTargetRow(null);
              setSelectedUserId(allUsers[0]?.id ?? '');
              setSelectedPlanId(plans[0]?.id ?? '');
              setReason('');
              setActionType('comp');
            }}
          >
            <Gift size={16} /> Assign Complimentary
          </button>
          <button className="btn btn-outline" onClick={load} disabled={loading}>
            <RefreshCw size={16} /> Refresh
          </button>
        </div>
      </div>

      {/* Filters */}
      <div className="card" style={{ padding: 14, display: 'flex', flexWrap: 'wrap', gap: 12 }}>
        <div style={{ flex: '1 1 260px', position: 'relative' }}>
          <Search
            size={16}
            color="var(--text-muted)"
            style={{ position: 'absolute', left: 12, top: '50%', transform: 'translateY(-50%)' }}
          />
          <input
            className="input"
            style={{ paddingLeft: 36 }}
            placeholder="Search customer, email, mobile, or plan..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
          />
        </div>
        <AppSelect
          style={{ width: 175 }}
          value={statusFilter}
          onChange={setStatusFilter}
          options={[
            { value: 'all', label: 'All Statuses' },
            { value: 'active', label: 'Active' },
            { value: 'expired', label: 'Expired' },
            { value: 'cancelled', label: 'Cancelled' },
            { value: 'pending', label: 'Pending' },
          ]}
        />
      </div>

      {/* Table */}
      <div className="card" style={{ overflowX: 'auto' }}>
        <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13 }}>
          <thead>
            <tr style={{ borderBottom: '1px solid var(--border)', textAlign: 'left', color: 'var(--text-secondary)' }}>
              <th style={{ padding: '12px 14px' }}>Customer</th>
              <th style={{ padding: '12px 14px' }}>Mobile</th>
              <th style={{ padding: '12px 14px' }}>Plan</th>
              <th style={{ padding: '12px 14px' }}>Amount</th>
              <th style={{ padding: '12px 14px' }}>Billing</th>
              <th style={{ padding: '12px 14px' }}>Payment</th>
              <th style={{ padding: '12px 14px' }}>Status</th>
              <th style={{ padding: '12px 14px' }}>Purchase</th>
              <th style={{ padding: '12px 14px' }}>Expiry</th>
              <th style={{ padding: '12px 14px' }}>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <SkeletonTableRows rows={5} cols={10} />
            ) : filteredRows.length === 0 ? (
              <tr>
                <td colSpan={10} style={{ padding: 28, textAlign: 'center', color: 'var(--text-secondary)' }}>
                  No customer subscriptions found.
                </td>
              </tr>
            ) : (
              filteredRows.map((r, idx) => (
                <tr key={r.subscriptionId} style={{ borderBottom: '1px solid var(--border-light)' }}>
                  <td style={{ padding: '12px 14px' }}>
                    <div style={{ fontWeight: 700 }}>{r.customerName}</div>
                    <div style={{ fontSize: 12, color: 'var(--text-secondary)' }}>{r.email}</div>
                  </td>
                  <td style={{ padding: '12px 14px' }}>{r.mobile || '—'}</td>
                  <td style={{ padding: '12px 14px', fontWeight: 600 }}>{r.currentPlan}</td>
                  <td style={{ padding: '12px 14px', fontWeight: 700 }}>₹{r.amountPaid}</td>
                  <td style={{ padding: '12px 14px', textTransform: 'capitalize' }}>{r.billingCycle}</td>
                  <td style={{ padding: '12px 14px' }}>
                    <span className={`badge ${r.paymentStatus === 'paid' ? 'badge-success' : 'badge-neutral'}`}>
                      {r.paymentStatus}
                    </span>
                  </td>
                  <td style={{ padding: '12px 14px' }}>
                    <span
                      className={`badge ${
                        r.subscriptionStatus === 'active'
                          ? 'badge-success'
                          : r.subscriptionStatus === 'expired'
                          ? 'badge-error'
                          : 'badge-neutral'
                      }`}
                    >
                      {r.subscriptionStatus}
                    </span>
                  </td>
                  <td style={{ padding: '12px 14px' }}>{formatDateShort(r.startDate)}</td>
                  <td style={{ padding: '12px 14px' }}>{formatDateShort(r.expiryDate)}</td>
                  <td style={{ padding: '12px 14px', position: 'relative' }}>
                    <div
                      onMouseDown={(e) => e.stopPropagation()}
                      style={{ position: 'relative', display: 'inline-block' }}
                    >
                      <button
                        type="button"
                        className="btn btn-outline"
                        style={{
                          padding: '6px 8px',
                          borderRadius: 10,
                          minWidth: 34,
                          justifyContent: 'center',
                        }}
                        title="Actions"
                        onClick={() =>
                          setOpenMenuId((prev) =>
                            prev === r.subscriptionId ? null : r.subscriptionId,
                          )
                        }
                      >
                        <MoreVertical size={16} />
                      </button>

                      {openMenuId === r.subscriptionId && (
                        <div
                          style={{
                            position: 'absolute',
                            right: 0,
                            ...(idx >= filteredRows.length - 2 && filteredRows.length > 2
                              ? { bottom: 'calc(100% + 6px)' }
                              : { top: 'calc(100% + 6px)' }),
                            minWidth: 185,
                            zIndex: 70,
                            background: '#FFFFFF',
                            border: '1px solid var(--border)',
                            borderRadius: 12,
                            padding: 6,
                            boxShadow: '0 14px 32px rgba(15, 23, 42, 0.14)',
                            display: 'flex',
                            flexDirection: 'column',
                            gap: 2,
                          }}
                        >
                          <button
                            type="button"
                            style={{
                              width: '100%',
                              display: 'flex',
                              alignItems: 'center',
                              gap: 9,
                              padding: '8px 10px',
                              fontSize: 13,
                              fontWeight: 600,
                              border: 'none',
                              borderRadius: 8,
                              background: 'transparent',
                              color: 'var(--text-primary)',
                              cursor: 'pointer',
                              textAlign: 'left',
                            }}
                            onClick={() => {
                              setOpenMenuId(null);
                              setTargetRow(r);
                              setReason('');
                              setActionType('extend');
                            }}
                          >
                            <CalendarPlus size={14} /> Extend Subscription
                          </button>

                          {r.subscriptionStatus === 'active' && (
                            <button
                              type="button"
                              style={{
                                width: '100%',
                                display: 'flex',
                                alignItems: 'center',
                                gap: 9,
                                padding: '8px 10px',
                                fontSize: 13,
                                fontWeight: 600,
                                border: 'none',
                                borderRadius: 8,
                                background: 'transparent',
                                color: 'var(--text-primary)',
                                cursor: 'pointer',
                                textAlign: 'left',
                              }}
                              onClick={() => {
                                setOpenMenuId(null);
                                setTargetRow(r);
                                setSelectedPlanId(r.planId ?? plans[0]?.id ?? '');
                                setReason('');
                                setActionType('change');
                              }}
                            >
                              <ArrowRightLeft size={14} /> Change Plan
                            </button>
                          )}

                          {r.isManual && r.subscriptionStatus === 'active' && (
                            <button
                              type="button"
                              style={{
                                width: '100%',
                                display: 'flex',
                                alignItems: 'center',
                                gap: 9,
                                padding: '8px 10px',
                                fontSize: 13,
                                fontWeight: 600,
                                border: 'none',
                                borderRadius: 8,
                                background: 'transparent',
                                color: 'var(--error)',
                                cursor: 'pointer',
                                textAlign: 'left',
                              }}
                              onClick={() => {
                                setOpenMenuId(null);
                                setTargetRow(r);
                                setReason('');
                                setActionType('revoke');
                              }}
                            >
                              <ShieldOff size={14} /> Revoke Access
                            </button>
                          )}

                          <button
                            type="button"
                            style={{
                              width: '100%',
                              display: 'flex',
                              alignItems: 'center',
                              gap: 9,
                              padding: '8px 10px',
                              fontSize: 13,
                              fontWeight: 600,
                              border: 'none',
                              borderRadius: 8,
                              background: 'transparent',
                              color: 'var(--text-primary)',
                              cursor: 'pointer',
                              textAlign: 'left',
                            }}
                            onClick={() => {
                              setOpenMenuId(null);
                              openTimeline(r);
                            }}
                          >
                            <History size={14} /> Timeline &amp; Payments
                          </button>
                        </div>
                      )}
                    </div>
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>

      {/* Admin Action Modal */}
      {actionType && (
        <div className="modal-backdrop" onClick={() => !mutating && setActionType(null)}>
          <div className="modal-panel" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ margin: '0 0 12px', fontSize: 18 }}>
              {actionType === 'extend'
                ? 'Extend Premium'
                : actionType === 'comp'
                ? 'Assign Complimentary Premium'
                : actionType === 'change'
                ? 'Change Subscription Plan'
                : 'Revoke Manual Premium Access'}
            </h3>
            <form onSubmit={handleActionSubmit} style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
              {actionType === 'comp' && !targetRow && (
                <AppSelect
                  style={{ width: '100%' }}
                  value={selectedUserId}
                  onChange={setSelectedUserId}
                  placeholder="Select customer..."
                  options={allUsers.map((u) => ({
                    value: u.id,
                    label: u.name || u.email,
                    subtitle: u.email,
                  }))}
                />
              )}

              {(actionType === 'comp' || actionType === 'change') && (
                <AppSelect
                  style={{ width: '100%' }}
                  value={selectedPlanId}
                  onChange={setSelectedPlanId}
                  placeholder="Select plan..."
                  options={plans.map((p) => ({
                    value: p.id,
                    label: p.name,
                    badge: `₹${p.monthlyPrice}/mo`,
                    badgeVariant: 'blue',
                  }))}
                />
              )}

              {(actionType === 'extend' || actionType === 'comp') && (
                <AppSelect
                  style={{ width: '100%' }}
                  value={cycle}
                  onChange={(val) => setCycle(val as 'monthly' | 'annual')}
                  options={[
                    { value: 'monthly', label: 'Add 1 Calendar Month' },
                    { value: 'annual', label: 'Add 1 Calendar Year' },
                  ]}
                />
              )}

              <input
                className="input"
                placeholder="Reason for audit log (required) *"
                value={reason}
                onChange={(e) => setReason(e.target.value)}
                required
              />

              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10 }}>
                <button type="button" className="btn btn-outline" onClick={() => setActionType(null)} disabled={mutating}>
                  Cancel
                </button>
                <button
                  type="submit"
                  className={`btn ${actionType === 'revoke' ? 'btn-danger' : 'btn-primary'}`}
                  disabled={mutating}
                >
                  {mutating ? 'Processing...' : 'Confirm'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Timeline Modal */}
      {timelineUser && (
        <div className="modal-backdrop" onClick={() => setTimelineUser(null)}>
          <div className="modal-panel" style={{ maxWidth: 580, maxHeight: '88vh', overflowY: 'auto' }} onClick={(e) => e.stopPropagation()}>
            <h3 style={{ margin: '0 0 4px', fontSize: 18 }}>Subscription Timeline</h3>
            <div style={{ fontSize: 13, color: 'var(--text-secondary)', marginBottom: 16 }}>
              {timelineUser.name} ({timelineUser.email})
            </div>

            <h4 style={{ margin: '0 0 8px', fontSize: 14 }}>Payment History</h4>
            {timelinePayments.length === 0 ? (
              <div style={{ fontSize: 13, color: 'var(--text-muted)', marginBottom: 16 }}>No Razorpay payments recorded.</div>
            ) : (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 8, marginBottom: 16 }}>
                {timelinePayments.map((p) => (
                  <div key={p.id} style={{ padding: 10, borderRadius: 8, border: '1px solid var(--border)', fontSize: 12.5 }}>
                    <div style={{ display: 'flex', justifyContent: 'space-between', fontWeight: 700 }}>
                      <span>{p.planName} ({p.billingCycle}) — ₹{p.amount}</span>
                      <span>{p.status}</span>
                    </div>
                    <div style={{ color: 'var(--text-secondary)', marginTop: 2 }}>
                      Order: {p.razorpayOrderId} {p.razorpayPaymentId ? `· Pay: ${p.razorpayPaymentId}` : ''}
                    </div>
                    <div style={{ color: 'var(--text-muted)' }}>{formatDateTime(p.createdAt)}</div>
                  </div>
                ))}
              </div>
            )}

            <h4 style={{ margin: '0 0 8px', fontSize: 14 }}>Admin Audit Logs</h4>
            {timelineLogs.length === 0 ? (
              <div style={{ fontSize: 13, color: 'var(--text-muted)' }}>No manual admin actions recorded.</div>
            ) : (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
                {timelineLogs.map((l) => (
                  <div key={l.id} style={{ padding: 10, borderRadius: 8, background: 'var(--surface-variant)', fontSize: 12.5 }}>
                    <div style={{ fontWeight: 700 }}>{l.action}</div>
                    <div>Reason: {l.reason}</div>
                    <div style={{ color: 'var(--text-muted)', marginTop: 2 }}>{formatDateTime(l.createdAt)}</div>
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  );
};
