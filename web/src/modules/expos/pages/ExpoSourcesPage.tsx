import React, { useEffect, useState } from 'react';
import {
  CheckCircle2,
  ExternalLink,
  Globe,
  Plus,
  RefreshCw,
  Trash2,
  X,
} from 'lucide-react';
import { useToast } from '../../../app/ToastContext';
import {
  addExpoSource,
  deleteExpoSource,
  fetchExpoSources,
  syncAllActiveExpoSources,
  syncSingleExpoSource,
  toggleExpoSourceActive,
} from '../services/exposApi';
import { ExpoSource } from '../types';

export const ExpoSourcesPage: React.FC = () => {
  const { showToast } = useToast();
  const [sources, setSources] = useState<ExpoSource[]>([]);
  const [loading, setLoading] = useState(true);
  const [syncingAll, setSyncingAll] = useState(false);
  const [busyId, setBusyId] = useState<string | null>(null);

  // Add Website modal state (pure website fields only — expos are auto-fetched from URL)
  const [showAddModal, setShowAddModal] = useState(false);
  const [name, setName] = useState('');
  const [url, setUrl] = useState('');
  const [city, setCity] = useState('');
  const [stateName, setStateName] = useState('');
  const [isActive, setIsActive] = useState(true);
  const [saving, setSaving] = useState(false);

  const load = async (forceRecheck = false) => {
    setLoading(true);
    try {
      const list = await fetchExpoSources(forceRecheck);
      setSources(list);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to load expo websites.', true);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, []);

  const handleToggleActive = async (source: ExpoSource) => {
    const next = !source.is_active;
    setBusyId(source.id);
    try {
      const res = await toggleExpoSourceActive(source, next);
      showToast(
        next
          ? `"${source.name}" Activated${res.syncedCount > 0 ? ` & synced ${res.syncedCount} expo(s)` : ' — visible in phone app'}.`
          : `"${source.name}" Deactivated — hidden from phone app.`,
      );
      await load();
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to update status.', true);
    } finally {
      setBusyId(null);
    }
  };

  const handleSyncOne = async (source: ExpoSource) => {
    setBusyId(source.id);
    try {
      const res = await syncSingleExpoSource(source);
      showToast(res.message);
      await load();
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Sync failed.', true);
    } finally {
      setBusyId(null);
    }
  };

  const handleSyncAll = async () => {
    setSyncingAll(true);
    try {
      const res = await syncAllActiveExpoSources();
      if (res.synced > 0) {
        showToast(
          `Synced ${res.synced} new expo(s) across ${res.sourcesChecked} active website(s)${
            res.alreadyFetched > 0 ? ` (${res.alreadyFetched} already fetched)` : ''
          }!`,
        );
      } else {
        showToast(
          `Checked ${res.sourcesChecked} active website(s) — all expos are already fetched & up to date.`,
        );
      }
      await load();
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Auto-sync failed.', true);
    } finally {
      setSyncingAll(false);
    }
  };

  const handleDelete = async (source: ExpoSource) => {
    if (!window.confirm(`Remove website "${source.name}" and its synced expos?`)) return;
    setBusyId(source.id);
    try {
      await deleteExpoSource(source);
      showToast(`Removed "${source.name}".`);
      await load();
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Delete failed.', true);
    } finally {
      setBusyId(null);
    }
  };

  const handleAddWebsite = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim() || !url.trim()) {
      showToast('Please enter both Website Name and Website URL.', true);
      return;
    }
    setSaving(true);
    try {
      const res = await addExpoSource({
        name,
        url,
        city,
        state: stateName,
        is_active: isActive,
      });
      showToast(res.syncNote);
      setShowAddModal(false);
      setName('');
      setUrl('');
      setCity('');
      setStateName('');
      setIsActive(true);
      await load();
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to add website.', true);
    } finally {
      setSaving(false);
    }
  };

  const activeCount = sources.filter((s) => s.is_active).length;
  const inactiveCount = sources.length - activeCount;

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18, maxWidth: 980 }}>
      {/* Header Row */}
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 12 }}>
        <div>
          <h1 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>Expo Source Websites</h1>
          <div style={{ fontSize: 13, color: 'var(--text-secondary)', marginTop: 3 }}>
            Websites synced into the user mobile app. Toggle Active / Deactive or add new Indian expo websites.
          </div>
        </div>

        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
          <button className="btn btn-outline" onClick={() => load(true)} disabled={loading}>
            <RefreshCw size={15} /> Refresh
          </button>
          <button className="btn btn-outline" onClick={handleSyncAll} disabled={syncingAll}>
            <CheckCircle2 size={15} /> {syncingAll ? 'Syncing...' : 'Sync Active Websites'}
          </button>
          <button className="btn btn-primary" onClick={() => setShowAddModal(true)}>
            <Plus size={16} /> Add Website
          </button>
        </div>
      </div>

      {/* KPI Strip */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, minmax(0, 1fr))', gap: 12 }}>
        <div className="card" style={{ padding: 14 }}>
          <div style={{ fontSize: 12, color: 'var(--text-secondary)', fontWeight: 600 }}>Total Websites</div>
          <div style={{ fontSize: 22, fontWeight: 800, marginTop: 4 }}>{sources.length}</div>
        </div>
        <div className="card" style={{ padding: 14 }}>
          <div style={{ fontSize: 12, color: '#059669', fontWeight: 600 }}>Active (Live in Phone App)</div>
          <div style={{ fontSize: 22, fontWeight: 800, color: '#059669', marginTop: 4 }}>{activeCount}</div>
        </div>
        <div className="card" style={{ padding: 14 }}>
          <div style={{ fontSize: 12, color: 'var(--text-secondary)', fontWeight: 600 }}>Deactivated</div>
          <div style={{ fontSize: 22, fontWeight: 800, color: 'var(--text-secondary)', marginTop: 4 }}>{inactiveCount}</div>
        </div>
      </div>

      <div className="card" style={{ padding: 18, display: 'flex', flexDirection: 'column', gap: 12 }}>
          {loading && sources.length === 0 ? (
            <div style={{ padding: 24, textAlign: 'center', color: 'var(--text-secondary)' }}>
              Loading expo websites...
            </div>
          ) : sources.length === 0 ? (
            <div style={{ padding: 28, textAlign: 'center', color: 'var(--text-secondary)' }}>
              No websites configured yet. Click <strong>Add Website</strong> to add an Indian expo website.
            </div>
          ) : (
            sources.map((s) => {
              const isBusy = busyId === s.id;
              return (
                <div
                  key={s.id}
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    gap: 14,
                    flexWrap: 'wrap',
                    padding: '14px 16px',
                    borderRadius: 12,
                    border: '1px solid var(--border)',
                    background: s.is_active ? 'rgba(5, 107, 235, 0.03)' : 'var(--surface-variant)',
                    opacity: s.is_active ? 1 : 0.78,
                  }}
                >
                  <div style={{ display: 'flex', alignItems: 'flex-start', gap: 12, flex: 1, minWidth: 260 }}>
                    <div
                      style={{
                        width: 38,
                        height: 38,
                        borderRadius: 10,
                        background: s.is_active ? 'rgba(5, 107, 235, 0.1)' : 'var(--surface)',
                        color: s.is_active ? 'var(--brand-blue)' : 'var(--text-muted)',
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                        flexShrink: 0,
                      }}
                    >
                      <Globe size={18} />
                    </div>

                    <div style={{ minWidth: 0 }}>
                      <div style={{ display: 'flex', alignItems: 'center', gap: 8, flexWrap: 'wrap' }}>
                        <span style={{ fontWeight: 700, fontSize: 14.5 }}>{s.name}</span>
                        <span className={`badge ${s.is_active ? 'badge-success' : 'badge-neutral'}`}>
                          {s.is_active ? 'Active' : 'Deactive'}
                        </span>
                        {(s.city || s.state) && (
                          <span className="badge badge-blue">
                            {[s.city, s.state].filter(Boolean).join(', ')}
                          </span>
                        )}
                      </div>

                      <div style={{ marginTop: 4, display: 'flex', alignItems: 'center', gap: 6, flexWrap: 'wrap' }}>
                        <a
                          href={s.url}
                          target="_blank"
                          rel="noreferrer"
                          style={{
                            fontSize: 12.5,
                            color: 'var(--brand-blue)',
                            textDecoration: 'none',
                            display: 'inline-flex',
                            alignItems: 'center',
                            gap: 4,
                            wordBreak: 'break-all',
                          }}
                        >
                          {s.url} <ExternalLink size={12} />
                        </a>
                      </div>

                      <div style={{ fontSize: 12, color: 'var(--text-secondary)', marginTop: 4 }}>
                        {s.last_sync_message || 'Ready'}
                        {s.last_synced_count > 0 ? ` • ${s.last_synced_count} expo(s)` : ''}
                        {s.last_synced_at
                          ? ` • Checked ${new Date(s.last_synced_at).toLocaleString()}`
                          : ''}
                      </div>
                    </div>
                  </div>

                  {/* Right Actions: Active/Deactive Toggle + Sync + Delete */}
                  <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                    <button
                      type="button"
                      disabled={isBusy}
                      onClick={() => handleToggleActive(s)}
                      className="btn"
                      style={{
                        padding: '8px 13px',
                        fontSize: 12.5,
                        background: s.is_active ? 'rgba(16, 185, 129, 0.14)' : 'var(--surface)',
                        color: s.is_active ? '#059669' : 'var(--text-secondary)',
                        border: `1px solid ${s.is_active ? 'rgba(16, 185, 129, 0.35)' : 'var(--border)'}`,
                      }}
                    >
                      {isBusy ? 'Updating...' : s.is_active ? 'Active (Click to Deactivate)' : 'Deactive (Click to Activate)'}
                    </button>

                    <button
                      type="button"
                      disabled={isBusy || !s.is_active}
                      onClick={() => handleSyncOne(s)}
                      className="btn btn-outline"
                      style={{ padding: '8px 12px', fontSize: 12.5 }}
                      title="Fetch events from this website now"
                    >
                      <RefreshCw size={14} /> Sync
                    </button>

                    <button
                      type="button"
                      disabled={isBusy}
                      onClick={() => handleDelete(s)}
                      className="btn btn-outline"
                      style={{ padding: '8px 10px', color: 'var(--error)' }}
                      title="Delete website"
                    >
                      <Trash2 size={14} />
                    </button>
                  </div>
                </div>
              );
            })
          )}
      </div>

      {/* Add Website Modal */}
      {showAddModal && (
        <div className="modal-backdrop" onClick={() => !saving && setShowAddModal(false)}>
          <div className="modal-panel" onClick={(e) => e.stopPropagation()}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 14 }}>
              <h2 style={{ margin: 0, fontSize: 18, fontWeight: 800 }}>Add Expo Website</h2>
              <button
                type="button"
                onClick={() => !saving && setShowAddModal(false)}
                style={{ border: 'none', background: 'transparent', color: 'var(--text-secondary)' }}
              >
                <X size={18} />
              </button>
            </div>

            <form onSubmit={handleAddWebsite} style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
              <div>
                <label style={{ display: 'block', fontSize: 12.5, fontWeight: 700, marginBottom: 4 }}>
                  Website / Organiser Name *
                </label>
                <input
                  className="input"
                  placeholder="e.g. Vibrant Gujarat Trade Show"
                  value={name}
                  onChange={(e) => setName(e.target.value)}
                  required
                />
              </div>

              <div>
                <label style={{ display: 'block', fontSize: 12.5, fontWeight: 700, marginBottom: 4 }}>
                  Official Website or Events URL *
                </label>
                <input
                  className="input"
                  placeholder="https://example-expo.in/events"
                  value={url}
                  onChange={(e) => setUrl(e.target.value)}
                  required
                />
              </div>

              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
                <div>
                  <label style={{ display: 'block', fontSize: 12.5, fontWeight: 600, marginBottom: 4 }}>
                    Default City
                  </label>
                  <input
                    className="input"
                    placeholder="e.g. Gandhinagar"
                    value={city}
                    onChange={(e) => setCity(e.target.value)}
                  />
                </div>
                <div>
                  <label style={{ display: 'block', fontSize: 12.5, fontWeight: 600, marginBottom: 4 }}>
                    State
                  </label>
                  <input
                    className="input"
                    placeholder="e.g. Gujarat"
                    value={stateName}
                    onChange={(e) => setStateName(e.target.value)}
                  />
                </div>
              </div>

              <label style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 13, cursor: 'pointer', marginTop: 4 }}>
                <input
                  type="checkbox"
                  checked={isActive}
                  onChange={(e) => setIsActive(e.target.checked)}
                />
                <span>Active immediately (sync & show fetched India expos in Admin & Mobile App)</span>
              </label>

              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 8, marginTop: 8 }}>
                <button
                  type="button"
                  className="btn btn-outline"
                  disabled={saving}
                  onClick={() => setShowAddModal(false)}
                >
                  Cancel
                </button>
                <button type="submit" className="btn btn-primary" disabled={saving}>
                  <Plus size={15} /> {saving ? 'Fetching & Syncing...' : 'Add & Sync Website'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};
