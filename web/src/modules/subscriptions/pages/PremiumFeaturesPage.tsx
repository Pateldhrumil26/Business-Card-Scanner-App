import React, { useEffect, useRef, useState } from 'react';
import { Check, ChevronDown, Crown, RefreshCw, Save } from 'lucide-react';
import { useToast } from '../../../app/ToastContext';
import {
  applyPlanFeaturesToSubscribers,
  fetchSubscriptionPlans,
  upsertSubscriptionPlan,
} from '../services/subscriptionsApi';
import { ALL_PREMIUM_FEATURES, SubscriptionPlan } from '../types';

export const PremiumFeaturesPage: React.FC = () => {
  const { showToast } = useToast();
  const [plans, setPlans] = useState<SubscriptionPlan[]>([]);
  const [selectedPlanId, setSelectedPlanId] = useState('');
  const [features, setFeatures] = useState<string[]>([]);
  const [monthlyScans, setMonthlyScans] = useState('500');
  const [batchLimit, setBatchLimit] = useState('25');
  const [applyToExisting, setApplyToExisting] = useState(true);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [planMenuOpen, setPlanMenuOpen] = useState(false);
  const planMenuRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    const onDocClick = (ev: MouseEvent) => {
      if (planMenuRef.current && !planMenuRef.current.contains(ev.target as Node)) {
        setPlanMenuOpen(false);
      }
    };
    document.addEventListener('mousedown', onDocClick);
    return () => document.removeEventListener('mousedown', onDocClick);
  }, []);

  const load = async () => {
    setLoading(true);
    try {
      const list = await fetchSubscriptionPlans();
      setPlans(list);
      if (list.length > 0) {
        const current = list.find((p) => p.id === selectedPlanId) ?? list[0];
        setSelectedPlanId(current.id);
        setFeatures(current.features);
        setMonthlyScans(String(current.limits.monthly_scans ?? 500));
        setBatchLimit(String(current.limits.batch_limit ?? 25));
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
      setFeatures(p.features);
      setMonthlyScans(String(p.limits.monthly_scans ?? 500));
      setBatchLimit(String(p.limits.batch_limit ?? 25));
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
      await upsertSubscriptionPlan({
        ...selectedPlan,
        features,
        limits: {
          ...selectedPlan.limits,
          monthly_scans: Math.max(0, Number(monthlyScans) || 0),
          batch_limit: Math.max(1, Number(batchLimit) || 25),
        },
      });
      if (applyToExisting) {
        const count = await applyPlanFeaturesToSubscribers(selectedPlan.id);
        showToast(`Features updated & synced to ${count} active subscriber(s).`);
      } else {
        showToast('Features updated for new subscribers.');
      }
      await load();
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to save features.', true);
    } finally {
      setSaving(false);
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18, maxWidth: 820 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 12 }}>
        <h1 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>Premium Feature Management</h1>
        <button className="btn btn-outline" onClick={load} disabled={loading}>
          <RefreshCw size={16} /> Refresh
        </button>
      </div>

      {plans.length === 0 ? (
        <div className="card" style={{ padding: 28, textAlign: 'center', color: 'var(--text-secondary)' }}>
          {loading ? 'Loading...' : 'Create a Premium Plan first to configure features.'}
        </div>
      ) : (
        <div className="card" style={{ padding: 20, display: 'flex', flexDirection: 'column', gap: 16 }}>
          <div ref={planMenuRef} style={{ position: 'relative', maxWidth: 380 }}>
            <label style={{ display: 'block', fontSize: 13, fontWeight: 700, marginBottom: 6 }}>
              Select Plan
            </label>
            <button
              type="button"
              onClick={() => setPlanMenuOpen((o) => !o)}
              style={{
                width: '100%',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 12,
                padding: '10px 14px',
                borderRadius: 12,
                border: planMenuOpen ? '1.5px solid var(--primary)' : '1px solid var(--border)',
                background: '#FFFFFF',
                cursor: 'pointer',
                boxShadow: planMenuOpen ? '0 0 0 3px rgba(37, 99, 235, 0.12)' : '0 1px 2px rgba(15, 23, 42, 0.04)',
                transition: 'all 0.15s ease',
                textAlign: 'left',
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', gap: 10, minWidth: 0 }}>
                <div
                  style={{
                    width: 32,
                    height: 32,
                    borderRadius: 9,
                    background: '#EFF6FF',
                    color: 'var(--primary)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    flexShrink: 0,
                  }}
                >
                  <Crown size={16} />
                </div>
                <div style={{ minWidth: 0 }}>
                  <div style={{ fontWeight: 700, fontSize: 14, color: 'var(--text-primary)', display: 'flex', alignItems: 'center', gap: 8 }}>
                    <span>{selectedPlan?.name ?? 'Select Plan'}</span>
                    {selectedPlan && (
                      <span className="badge badge-blue" style={{ fontSize: 11 }}>
                        ₹{selectedPlan.monthlyPrice}/mo
                      </span>
                    )}
                  </div>
                  {selectedPlan && (
                    <div style={{ fontSize: 11.5, color: 'var(--text-secondary)', marginTop: 1 }}>
                      {selectedPlan.features.length} feature(s) • {selectedPlan.limits.monthly_scans ?? 'Unlimited'} scans/mo
                    </div>
                  )}
                </div>
              </div>
              <ChevronDown
                size={17}
                color="var(--text-secondary)"
                style={{
                  transform: planMenuOpen ? 'rotate(180deg)' : 'rotate(0deg)',
                  transition: 'transform 0.15s ease',
                  flexShrink: 0,
                }}
              />
            </button>

            {planMenuOpen && (
              <div
                style={{
                  position: 'absolute',
                  top: 'calc(100% + 6px)',
                  left: 0,
                  right: 0,
                  zIndex: 40,
                  background: '#FFFFFF',
                  border: '1px solid var(--border)',
                  borderRadius: 14,
                  padding: 6,
                  boxShadow: '0 14px 32px rgba(15, 23, 42, 0.12)',
                  display: 'flex',
                  flexDirection: 'column',
                  gap: 4,
                }}
              >
                {plans.map((p) => {
                  const isSelected = p.id === selectedPlanId;
                  return (
                    <button
                      key={p.id}
                      type="button"
                      onClick={() => {
                        handlePlanChange(p.id);
                        setPlanMenuOpen(false);
                      }}
                      style={{
                        width: '100%',
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'space-between',
                        gap: 10,
                        padding: '10px 12px',
                        borderRadius: 10,
                        border: 'none',
                        background: isSelected ? '#EFF6FF' : 'transparent',
                        cursor: 'pointer',
                        textAlign: 'left',
                      }}
                    >
                      <div>
                        <div style={{ fontWeight: 700, fontSize: 13.5, color: isSelected ? 'var(--primary)' : 'var(--text-primary)' }}>
                          {p.name}
                        </div>
                        <div style={{ fontSize: 11.5, color: 'var(--text-secondary)' }}>
                          ₹{p.monthlyPrice}/mo • ₹{p.annualPrice}/yr • {p.features.length} features
                        </div>
                      </div>
                      <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                        <span className={`badge ${p.isActive ? 'badge-success' : 'badge-neutral'}`} style={{ fontSize: 10.5 }}>
                          {p.isActive ? 'Active' : 'Inactive'}
                        </span>
                        {isSelected && <Check size={16} color="var(--primary)" />}
                      </div>
                    </button>
                  );
                })}
              </div>
            )}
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
                Batch Scan Limit
              </label>
              <input className="input" type="number" min="1" value={batchLimit} onChange={(e) => setBatchLimit(e.target.value)} />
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
                      {f.label}{' '}
                      <code style={{ fontSize: 11.5, color: 'var(--text-muted)', fontWeight: 500 }}>
                        ({f.key})
                      </code>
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
