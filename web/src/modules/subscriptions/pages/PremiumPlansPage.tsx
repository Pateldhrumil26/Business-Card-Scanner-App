import React, { useEffect, useState } from 'react';
import { Check, Pencil, Plus, Power, RefreshCw, Trash2 } from 'lucide-react';
import { useToast } from '../../../app/ToastContext';
import { SkeletonCardList } from '../../../shared/components/SkeletonLoader';
import {
  applyPlanFeaturesToSubscribers,
  deleteSubscriptionPlan,
  fetchSubscriptionPlans,
  upsertSubscriptionPlan,
} from '../services/subscriptionsApi';
import { ALL_PREMIUM_FEATURES, SubscriptionPlan } from '../types';

export const PremiumPlansPage: React.FC = () => {
  const { showToast } = useToast();
  const [plans, setPlans] = useState<SubscriptionPlan[]>([]);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);

  const [modalOpen, setModalOpen] = useState(false);
  const [editingId, setEditingId] = useState<string | undefined>(undefined);
  const [name, setName] = useState('');
  const [description, setDescription] = useState('');
  const [monthlyPrice, setMonthlyPrice] = useState('299');
  const [annualPrice, setAnnualPrice] = useState('2499');
  const [annualSavePercent, setAnnualSavePercent] = useState('');
  const [monthlyScansLimit, setMonthlyScansLimit] = useState('500');
  const [annualScansLimit, setAnnualScansLimit] = useState('6000');
  const [batchLimit, setBatchLimit] = useState('25');
  const [annualBatchLimit, setAnnualBatchLimit] = useState('25');
  const [features, setFeatures] = useState<string[]>(ALL_PREMIUM_FEATURES.map((f) => f.key));
  const [isActive, setIsActive] = useState(true);
  const [applyToExisting, setApplyToExisting] = useState(false);

  const load = async () => {
    setLoading(true);
    try {
      setPlans(await fetchSubscriptionPlans());
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to load plans.', true);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, []);

  const openCreate = () => {
    setEditingId(undefined);
    setName('');
    setDescription('');
    setMonthlyPrice('299');
    setAnnualPrice('2499');
    setAnnualSavePercent('');
    setMonthlyScansLimit('500');
    setAnnualScansLimit('6000');
    setBatchLimit('25');
    setAnnualBatchLimit('25');
    setFeatures(ALL_PREMIUM_FEATURES.map((f) => f.key));
    setIsActive(true);
    setApplyToExisting(false);
    setModalOpen(true);
  };

  const validFeatureKeys = new Set(ALL_PREMIUM_FEATURES.map((f) => f.key));

  const openEdit = (p: SubscriptionPlan) => {
    setEditingId(p.id);
    setName(p.name);
    setDescription(p.description);
    setMonthlyPrice(String(p.monthlyPrice));
    setAnnualPrice(String(p.annualPrice));
    setAnnualSavePercent(
      p.limits.annual_save_percent != null && p.limits.annual_save_percent > 0
        ? String(p.limits.annual_save_percent)
        : '',
    );
    const mScans = p.limits.monthly_scans ?? 500;
    const mBatch = p.limits.batch_limit ?? 25;
    setMonthlyScansLimit(String(mScans));
    setAnnualScansLimit(String(p.limits.annual_scans ?? mScans * 12));
    setBatchLimit(String(mBatch));
    setAnnualBatchLimit(String(p.limits.annual_batch_limit ?? mBatch));
    setFeatures(p.features.filter((k) => validFeatureKeys.has(k)));
    setIsActive(p.isActive);
    setApplyToExisting(true);
    setModalOpen(true);
  };

  const toggleFeature = (key: string) => {
    setFeatures((prev) =>
      prev.includes(key) ? prev.filter((k) => k !== key) : [...prev, key],
    );
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    const mPrice = Number(monthlyPrice);
    const aPrice = Number(annualPrice);
    if (!name.trim() || !Number.isFinite(mPrice) || !Number.isFinite(aPrice) || mPrice < 0 || aPrice < 0) {
      showToast('Enter valid plan name and prices.', true);
      return;
    }

    setSaving(true);
    try {
      const saved = await upsertSubscriptionPlan({
        id: editingId,
        name,
        description,
        monthlyPrice: mPrice,
        annualPrice: aPrice,
        features: features.filter((k) => validFeatureKeys.has(k)),
        limits: {
          monthly_scans: Math.max(0, Number(monthlyScansLimit) || 0),
          annual_scans: Math.max(0, Number(annualScansLimit) || 0),
          batch_limit: Math.max(1, Number(batchLimit) || 25),
          annual_batch_limit: Math.max(1, Number(annualBatchLimit) || 25),
          ...(annualSavePercent.trim() !== '' && Number(annualSavePercent) > 0
            ? { annual_save_percent: Math.min(99, Math.round(Number(annualSavePercent))) }
            : {}),
        },
        isActive,
      });

      if (editingId && applyToExisting) {
        const updatedCount = await applyPlanFeaturesToSubscribers(saved.id);
        showToast(`Plan saved & features applied to ${updatedCount} active subscriber(s).`);
      } else {
        showToast(editingId ? 'Plan updated (new price applies to new purchases).' : 'Premium plan created.');
      }

      setModalOpen(false);
      await load();
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to save plan.', true);
    } finally {
      setSaving(false);
    }
  };

  const handleToggleActive = async (p: SubscriptionPlan) => {
    try {
      await upsertSubscriptionPlan({ ...p, isActive: !p.isActive });
      showToast(!p.isActive ? 'Plan activated.' : 'Plan deactivated.');
      await load();
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to update plan status.', true);
    }
  };

  const handleDeletePlan = async (p: SubscriptionPlan) => {
    const confirmed = window.confirm(
      `Delete plan "${p.name}"?\n\nExisting active subscribers keep their current access & payment history until expiry, and new users will no longer see this plan.`,
    );
    if (!confirmed) return;
    try {
      await deleteSubscriptionPlan(p.id);
      showToast(`Plan "${p.name}" deleted.`);
      await load();
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to delete plan.', true);
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 12 }}>
        <h1 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>Plans &amp; Features ({plans.length})</h1>
        <div style={{ display: 'flex', gap: 10 }}>
          <button className="btn btn-outline" onClick={load} disabled={loading}>
            <RefreshCw size={16} /> Refresh
          </button>
          <button className="btn btn-primary" onClick={openCreate}>
            <Plus size={16} /> Create Plan
          </button>
        </div>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(320px, 1fr))', gap: 16 }}>
        {loading ? (
          <SkeletonCardList count={3} showAvatar={false} />
        ) : plans.length === 0 ? (
          <div className="card" style={{ padding: 32, textAlign: 'center', color: 'var(--text-secondary)' }}>
            No subscription plans configured yet.
          </div>
        ) : (
          plans.map((p) => (
            <div key={p.id} className="card" style={{ padding: 20, display: 'flex', flexDirection: 'column', gap: 12 }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', gap: 10 }}>
                <div>
                  <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                    <h2 style={{ margin: 0, fontSize: 18, fontWeight: 800 }}>{p.name}</h2>
                    <span className={`badge ${p.isActive ? 'badge-success' : 'badge-error'}`}>
                      {p.isActive ? 'Active' : 'Inactive'}
                    </span>
                  </div>
                  <p style={{ margin: '6px 0 0', fontSize: 13, color: 'var(--text-secondary)', lineHeight: 1.45 }}>
                    {p.description}
                  </p>
                </div>
              </div>

              <div style={{ display: 'flex', gap: 16, padding: '12px 14px', borderRadius: 10, background: 'var(--surface-variant)' }}>
                <div>
                  <div style={{ fontSize: 11.5, color: 'var(--text-secondary)', fontWeight: 600 }}>Monthly</div>
                  <div style={{ fontSize: 20, fontWeight: 800 }}>₹{p.monthlyPrice}</div>
                </div>
                <div style={{ width: 1, background: 'var(--border)' }} />
                <div>
                  <div style={{ fontSize: 11.5, color: 'var(--text-secondary)', fontWeight: 600 }}>Annual</div>
                  <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                    <div style={{ fontSize: 20, fontWeight: 800 }}>₹{p.annualPrice}</div>
                    {(() => {
                      const pct =
                        p.limits.annual_save_percent != null && p.limits.annual_save_percent > 0
                          ? p.limits.annual_save_percent
                          : p.monthlyPrice > 0 && p.annualPrice > 0 && p.annualPrice < p.monthlyPrice * 12
                          ? Math.round(((p.monthlyPrice * 12 - p.annualPrice) / (p.monthlyPrice * 12)) * 100)
                          : 0;
                      return pct > 0 ? (
                        <span className="badge badge-success" style={{ fontSize: 11 }}>
                          Save {pct}%
                        </span>
                      ) : null;
                    })()}
                  </div>
                </div>
              </div>

              <div style={{ fontSize: 12.5, color: 'var(--text-secondary)' }}>
                Monthly: <strong>{p.limits.monthly_scans ?? 'Unlimited'}</strong> scans ·{' '}
                <strong>{p.limits.batch_limit ?? 25}</strong> batch | Annual:{' '}
                <strong>{p.limits.annual_scans ?? (p.limits.monthly_scans != null ? p.limits.monthly_scans * 12 : 'Unlimited')}</strong> scans ·{' '}
                <strong>{p.limits.annual_batch_limit ?? p.limits.batch_limit ?? 25}</strong> batch
              </div>

              <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
                {p.features
                  .filter((fk) => validFeatureKeys.has(fk))
                  .map((fk) => {
                    const meta = ALL_PREMIUM_FEATURES.find((f) => f.key === fk);
                    return (
                      <span key={fk} className="badge badge-blue" style={{ gap: 4 }}>
                        <Check size={12} /> {meta?.label ?? fk}
                      </span>
                    );
                  })}
              </div>

              <div style={{ display: 'flex', gap: 8, marginTop: 'auto', paddingTop: 8 }}>
                <button className="btn btn-outline" style={{ flex: 1, padding: '8px 12px' }} onClick={() => openEdit(p)}>
                  <Pencil size={14} /> Edit Plan
                </button>
                <button
                  className="btn btn-outline"
                  style={{
                    padding: '8px 12px',
                    color: p.isActive ? 'var(--error)' : '#059669',
                  }}
                  onClick={() => handleToggleActive(p)}
                >
                  <Power size={14} /> {p.isActive ? 'Deactivate' : 'Activate'}
                </button>
                <button
                  className="btn btn-outline"
                  title="Delete Plan"
                  style={{
                    padding: '8px 10px',
                    color: 'var(--error)',
                  }}
                  onClick={() => handleDeletePlan(p)}
                >
                  <Trash2 size={14} />
                </button>
              </div>
            </div>
          ))
        )}
      </div>

      {modalOpen && (
        <div className="modal-backdrop" onClick={() => !saving && setModalOpen(false)}>
          <div
            className="modal-panel"
            style={{ maxWidth: 520, maxHeight: '90vh', overflowY: 'auto' }}
            onClick={(e) => e.stopPropagation()}
          >
            <h3 style={{ margin: '0 0 14px', fontSize: 18 }}>
              {editingId ? 'Edit Premium Plan' : 'Create Premium Plan'}
            </h3>
            <form onSubmit={handleSave} style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
              <input className="input" placeholder="Plan Name (e.g. ScanX Pro) *" value={name} onChange={(e) => setName(e.target.value)} required />
              <input className="input" placeholder="Description" value={description} onChange={(e) => setDescription(e.target.value)} />

              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr 1fr', gap: 10 }}>
                <div>
                  <label style={{ fontSize: 12, fontWeight: 600, color: 'var(--text-secondary)' }}>Monthly Price (₹) *</label>
                  <input className="input" type="number" min="0" step="1" value={monthlyPrice} onChange={(e) => setMonthlyPrice(e.target.value)} required />
                </div>
                <div>
                  <label style={{ fontSize: 12, fontWeight: 600, color: 'var(--text-secondary)' }}>Annual Price (₹) *</label>
                  <input className="input" type="number" min="0" step="1" value={annualPrice} onChange={(e) => setAnnualPrice(e.target.value)} required />
                </div>
                <div>
                  <label style={{ fontSize: 12, fontWeight: 600, color: 'var(--text-secondary)' }}>
                    Annual Save % (Auto:{' '}
                    {Number(monthlyPrice) > 0 && Number(annualPrice) > 0 && Number(annualPrice) < Number(monthlyPrice) * 12
                      ? Math.round(((Number(monthlyPrice) * 12 - Number(annualPrice)) / (Number(monthlyPrice) * 12)) * 100)
                      : 0}
                    %)
                  </label>
                  <input
                    className="input"
                    type="number"
                    min="0"
                    max="99"
                    placeholder="Auto"
                    value={annualSavePercent}
                    onChange={(e) => setAnnualSavePercent(e.target.value)}
                  />
                </div>
              </div>

              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
                <div>
                  <label style={{ fontSize: 12, fontWeight: 600, color: 'var(--text-secondary)' }}>Monthly Scans Limit</label>
                  <input className="input" type="number" min="0" value={monthlyScansLimit} onChange={(e) => setMonthlyScansLimit(e.target.value)} />
                </div>
                <div>
                  <label style={{ fontSize: 12, fontWeight: 600, color: 'var(--text-secondary)' }}>Annual Scans Limit</label>
                  <input className="input" type="number" min="0" value={annualScansLimit} onChange={(e) => setAnnualScansLimit(e.target.value)} />
                </div>
                <div>
                  <label style={{ fontSize: 12, fontWeight: 600, color: 'var(--text-secondary)' }}>Monthly Batch Scan Limit</label>
                  <input className="input" type="number" min="1" value={batchLimit} onChange={(e) => setBatchLimit(e.target.value)} />
                </div>
                <div>
                  <label style={{ fontSize: 12, fontWeight: 600, color: 'var(--text-secondary)' }}>Annual Batch Scan Limit</label>
                  <input className="input" type="number" min="1" value={annualBatchLimit} onChange={(e) => setAnnualBatchLimit(e.target.value)} />
                </div>
              </div>

              <div>
                <div style={{ fontSize: 12.5, fontWeight: 700, marginBottom: 6 }}>Included Premium Features</div>
                <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
                  {ALL_PREMIUM_FEATURES.map((f) => (
                    <label key={f.key} style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 13, cursor: 'pointer' }}>
                      <input
                        type="checkbox"
                        checked={features.includes(f.key)}
                        onChange={() => toggleFeature(f.key)}
                      />
                      <span>{f.label}</span>
                    </label>
                  ))}
                </div>
              </div>

              <label style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 13, cursor: 'pointer' }}>
                <input type="checkbox" checked={isActive} onChange={(e) => setIsActive(e.target.checked)} />
                <span>Plan is Active (visible to Flutter users)</span>
              </label>

              {editingId && (
                <label
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    gap: 8,
                    fontSize: 12.5,
                    background: 'var(--surface-variant)',
                    padding: '10px 12px',
                    borderRadius: 8,
                    cursor: 'pointer',
                  }}
                >
                  <input
                    type="checkbox"
                    checked={applyToExisting}
                    onChange={(e) => setApplyToExisting(e.target.checked)}
                  />
                  <span>
                    Apply updated features & limits to existing active subscribers (existing billing amounts remain unchanged)
                  </span>
                </label>
              )}

              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10, marginTop: 6 }}>
                <button type="button" className="btn btn-outline" onClick={() => setModalOpen(false)} disabled={saving}>
                  Cancel
                </button>
                <button type="submit" className="btn btn-primary" disabled={saving}>
                  {saving ? 'Saving...' : 'Save Plan'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};
