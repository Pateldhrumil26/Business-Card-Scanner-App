import React, { useEffect, useState } from 'react';
import { Crown, RefreshCw, Save } from 'lucide-react';
import { useToast } from '../../../app/ToastContext';
import { AppSelect } from '../../../shared/components/AppSelect';
import {
  applyPlanFeaturesToSubscribers,
  fetchSubscriptionPlans,
  upsertSubscriptionPlan,
} from '../services/subscriptionsApi';
import { ALL_PREMIUM_FEATURES, SubscriptionPlan } from '../types';

export const PremiumFeaturesPage: React.FC<{ embedded?: boolean; onSaved?: () => void }> = ({
  embedded = false,
  onSaved,
}) => {
  const { showToast } = useToast();
  const [plans, setPlans] = useState<SubscriptionPlan[]>([]);
  const [selectedPlanId, setSelectedPlanId] = useState('');
  const [features, setFeatures] = useState<string[]>([]);
  const [monthlyScans, setMonthlyScans] = useState('500');
  const [annualScans, setAnnualScans] = useState('6000');
  const [batchLimit, setBatchLimit] = useState('25');
  const [annualBatchLimit, setAnnualBatchLimit] = useState('25');
  const [applyToExisting, setApplyToExisting] = useState(true);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);

  const load = async () => {
    setLoading(true);
    try {
      const list = await fetchSubscriptionPlans();
      setPlans(list);
      if (list.length > 0) {
        const current = list.find((p) => p.id === selectedPlanId) ?? list[0];
        const validKeys = new Set(ALL_PREMIUM_FEATURES.map((f) => f.key));
        setSelectedPlanId(current.id);
        setFeatures(current.features.filter((k) => validKeys.has(k)));
        const mScans = current.limits.monthly_scans ?? 500;
        const mBatch = current.limits.batch_limit ?? 25;
        setMonthlyScans(String(mScans));
        setAnnualScans(String(current.limits.annual_scans ?? mScans * 12));
        setBatchLimit(String(mBatch));
        setAnnualBatchLimit(String(current.limits.annual_batch_limit ?? mBatch));
      }
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to load plans.', true);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, []);

  const selectedPlan = plans.find((p) => p.id === selectedPlanId) ?? null;

  const handlePlanChange = (pid: string) => {
    setSelectedPlanId(pid);
    const p = plans.find((x) => x.id === pid);
    if (p) {
      const validKeys = new Set(ALL_PREMIUM_FEATURES.map((f) => f.key));
      setFeatures(p.features.filter((k) => validKeys.has(k)));
      const mScans = p.limits.monthly_scans ?? 500;
      const mBatch = p.limits.batch_limit ?? 25;
      setMonthlyScans(String(mScans));
      setAnnualScans(String(p.limits.annual_scans ?? mScans * 12));
      setBatchLimit(String(mBatch));
      setAnnualBatchLimit(String(p.limits.annual_batch_limit ?? mBatch));
    }
  };

  const toggleFeature = (key: string) => {
    setFeatures((prev) =>
      prev.includes(key) ? prev.filter((k) => k !== key) : [...prev, key],
    );
  };

  const handleSave = async () => {
    if (!selectedPlan) return;
    setSaving(true);
    try {
      const validKeys = new Set(ALL_PREMIUM_FEATURES.map((f) => f.key));
      await upsertSubscriptionPlan({
        ...selectedPlan,
        features: features.filter((k) => validKeys.has(k)),
        limits: {
          ...selectedPlan.limits,
          monthly_scans: Math.max(0, Number(monthlyScans) || 0),
          annual_scans: Math.max(0, Number(annualScans) || 0),
          batch_limit: Math.max(1, Number(batchLimit) || 25),
          annual_batch_limit: Math.max(1, Number(annualBatchLimit) || 25),
        },
      });
      if (applyToExisting) {
        const count = await applyPlanFeaturesToSubscribers(selectedPlan.id);
        showToast(`Features updated & synced to ${count} active subscriber(s).`);
      } else {
        showToast('Features updated for new subscribers.');
      }
      await load();
      onSaved?.();
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to save features.', true);
    } finally {
      setSaving(false);
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18, maxWidth: embedded ? '100%' : 820 }}>
      {!embedded && (
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 12 }}>
          <h1 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>Premium Feature Management</h1>
          <button className="btn btn-outline" onClick={load} disabled={loading}>
            <RefreshCw size={16} /> Refresh
          </button>
        </div>
      )}

      {plans.length === 0 ? (
        <div className="card" style={{ padding: 28, textAlign: 'center', color: 'var(--text-secondary)' }}>
          {loading ? 'Loading...' : 'Create a Premium Plan first to configure features.'}
        </div>
      ) : (
        <div className="card" style={{ padding: 20, display: 'flex', flexDirection: 'column', gap: 16 }}>
          <div style={{ maxWidth: 380 }}>
            <label style={{ display: 'block', fontSize: 13, fontWeight: 700, marginBottom: 6 }}>
              Select Plan
            </label>
            <AppSelect
              compact={false}
              icon={<Crown size={16} />}
              value={selectedPlanId}
              onChange={handlePlanChange}
              options={plans.map((p) => ({
                value: p.id,
                label: p.name,
                subtitle: `${p.features.length} feature(s) • ${p.limits.monthly_scans ?? 'Unlimited'} scans/mo`,
                badge: `₹${p.monthlyPrice}/mo`,
                badgeVariant: 'blue',
              }))}
            />
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 12 }}>
            <div>
              <label style={{ display: 'block', fontSize: 12.5, fontWeight: 600, marginBottom: 4 }}>
                Monthly Scans Limit
              </label>
              <input className="input" type="number" min="0" value={monthlyScans} onChange={(e) => setMonthlyScans(e.target.value)} />
            </div>
            <div>
              <label style={{ display: 'block', fontSize: 12.5, fontWeight: 600, marginBottom: 4 }}>
                Annual Scans Limit
              </label>
              <input className="input" type="number" min="0" value={annualScans} onChange={(e) => setAnnualScans(e.target.value)} />
            </div>
            <div>
              <label style={{ display: 'block', fontSize: 12.5, fontWeight: 600, marginBottom: 4 }}>
                Monthly Batch Scan Limit
              </label>
              <input className="input" type="number" min="1" value={batchLimit} onChange={(e) => setBatchLimit(e.target.value)} />
            </div>
            <div>
              <label style={{ display: 'block', fontSize: 12.5, fontWeight: 600, marginBottom: 4 }}>
                Annual Batch Scan Limit
              </label>
              <input className="input" type="number" min="1" value={annualBatchLimit} onChange={(e) => setAnnualBatchLimit(e.target.value)} />
            </div>
          </div>

          <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
            {ALL_PREMIUM_FEATURES.map((f) => {
              const enabled = features.includes(f.key);
              return (
                <label
                  key={f.key}
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    padding: '12px 14px',
                    borderRadius: 10,
                    border: '1px solid var(--border)',
                    background: enabled ? 'rgba(5, 107, 235, 0.04)' : 'var(--surface)',
                    cursor: 'pointer',
                  }}
                >
                  <div>
                    <div style={{ fontWeight: 700, fontSize: 14 }}>
                      {f.label}
                    </div>
                    <div style={{ fontSize: 12.5, color: 'var(--text-secondary)', marginTop: 2 }}>
                      {f.description}
                    </div>
                  </div>
                  <input
                    type="checkbox"
                    checked={enabled}
                    onChange={() => toggleFeature(f.key)}
                    style={{ width: 18, height: 18 }}
                  />
                </label>
              );
            })}
          </div>

          <label style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 13, cursor: 'pointer' }}>
            <input
              type="checkbox"
              checked={applyToExisting}
              onChange={(e) => setApplyToExisting(e.target.checked)}
            />
            <span>Apply feature & limit changes to existing active subscribers immediately</span>
          </label>

          <div style={{ display: 'flex', justifyContent: 'flex-end' }}>
            <button className="btn btn-primary" onClick={handleSave} disabled={saving}>
              <Save size={16} /> {saving ? 'Saving...' : 'Save Feature Permissions'}
            </button>
          </div>
        </div>
      )}
    </div>
  );
};
