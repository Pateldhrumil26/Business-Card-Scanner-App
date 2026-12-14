import React, { useEffect, useState } from 'react';
import { ErpActionMenu, ErpPagination } from '../../../shared/components/ErpTableControls';
import { SkeletonTableRows } from '../../../shared/components/SkeletonLoader';
import {
  CheckCircle2,
  ExternalLink,
  Globe,
  Plus,
  Power,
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

const PAGE_SIZE = 10;

export const ExpoSourcesPage: React.FC = () => {
  const { showToast } = useToast();
  const [sources, setSources] = useState<ExpoSource[]>([]);
  const [loading, setLoading] = useState(true);
  const [syncingAll, setSyncingAll] = useState(false);
  const [busyId, setBusyId] = useState<string | null>(null);
  const [page, setPage] = useState(1);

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

      <div className="card" style={{ overflowX: 'auto' }}>
        <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13 }}>
          <thead>
            <tr
              style={{
                borderBottom: '1px solid var(--border)',
                background: '#F8FAFC',
                textAlign: 'left',
                color: 'var(--text-secondary)',
                fontSize: 12,
                textTransform: 'uppercase',
                letterSpacing: '0.03em',
              }}
            >
              <th style={{ padding: '12px 14px', width: 44 }}>#</th>
              <th style={{ padding: '12px 14px' }}>Website</th>
              <th style={{ padding: '12px 14px' }}>Location</th>
              <th style={{ padding: '12px 14px' }}>Sync Status</th>
              <th style={{ padding: '12px 14px' }}>Status</th>
              <th style={{ padding: '12px 14px', textAlign: 'right', width: 72 }}>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading && sources.length === 0 ? (
              <SkeletonTableRows rows={6} cols={6} />
            ) : sources.length === 0 ? (
              <tr>
                <td colSpan={6} style={{ padding: 36, textAlign: 'center', color: 'var(--text-secondary)' }}>
                  No websites configured yet. Click <strong>Add Website</strong> to add an Indian expo website.
                </td>
              </tr>
            ) : (
              (() => {
                const totalPages = Math.max(1, Math.ceil(sources.length / PAGE_SIZE));
                const safePage = Math.min(page, totalPages);
                const startIndex = (safePage - 1) * PAGE_SIZE;
                const paginatedSources = sources.slice(startIndex, startIndex + PAGE_SIZE);
                return paginatedSources.map((s, idx) => {
                  const isBusy = busyId === s.id;
                  return (
                    <tr
                      key={s.id}
                      style={{
                        borderBottom: '1px solid var(--border-light)',
                        opacity: s.is_active ? 1 : 0.72,
                      }}
                    >
                      <td style={{ padding: '12px 14px', color: 'var(--text-muted)', fontWeight: 600 }}>
                        {startIndex + idx + 1}
                      </td>
                      <td style={{ padding: '12px 14px', minWidth: 250 }}>
                        <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                          <div
                            style={{
                              width: 36,
                              height: 36,
                              borderRadius: 10,
                              background: s.is_active ? 'rgba(5, 107, 235, 0.1)' : 'var(--surface-variant)',
                              color: s.is_active ? 'var(--brand-blue)' : 'var(--text-muted)',
                              display: 'flex',
                              alignItems: 'center',
                              justifyContent: 'center',
                              flexShrink: 0,
                            }}
                          >
                            <Globe size={16} />
                          </div>
                          <div style={{ minWidth: 0 }}>
                            <div style={{ fontWeight: 700, fontSize: 13.5, color: 'var(--text-primary)' }}>
                              {s.name}
                            </div>
                            <a
                              href={s.url}
                              target="_blank"
                              rel="noreferrer"
                              style={{
                                fontSize: 12,
                                color: 'var(--brand-blue)',
                                textDecoration: 'none',
                                display: 'inline-flex',
                                alignItems: 'center',
                                gap: 4,
                                marginTop: 2,
                                wordBreak: 'break-all',
                              }}
                            >
                              {s.url} <ExternalLink size={11} />
                            </a>
                          </div>
                        </div>
                      </td>
                      <td style={{ padding: '12px 14px', whiteSpace: 'nowrap' }}>
                        {s.city || s.state ? (
                          <span className="badge badge-blue">
                            {[s.city, s.state].filter(Boolean).join(', ')}
                          </span>
                        ) : (
                          <span style={{ color: 'var(--text-muted)' }}>Pan-India</span>
                        )}
                      </td>
                      <td style={{ padding: '12px 14px', color: 'var(--text-secondary)', maxWidth: 280 }}>
                        <div>{s.last_sync_message || 'Ready'}</div>
                        <div style={{ fontSize: 11.5, color: 'var(--text-muted)', marginTop: 2 }}>
                          {s.last_synced_count > 0 ? `${s.last_synced_count} expo(s)` : '0 expos'}
                          {s.last_synced_at
                            ? ` · ${new Date(s.last_synced_at).toLocaleString()}`
                            : ''}
                        </div>
                      </td>
                      <td style={{ padding: '12px 14px', whiteSpace: 'nowrap' }}>
                        <span className={`badge ${s.is_active ? 'badge-success' : 'badge-neutral'}`}>
                          {s.is_active ? 'Active' : 'Deactive'}
                        </span>
                      </td>
                      <td style={{ padding: '12px 14px', textAlign: 'right' }}>
                        <ErpActionMenu
                          openUpward={idx >= paginatedSources.length - 2 && paginatedSources.length > 2}
                          actions={[
                            {
                              label: isBusy
                                ? 'Updating...'
                                : s.is_active
                                ? 'Deactivate Website'
                                : 'Activate Website',
                              icon: <Power size={14} />,
                              disabled: isBusy,
                              onClick: () => handleToggleActive(s),
                            },
                            {
                              label: 'Sync Now',
                              icon: <RefreshCw size={14} />,
                              disabled: isBusy || !s.is_active,
                              onClick: () => handleSyncOne(s),
                            },
                            {
                              label: 'Delete Website',
                              icon: <Trash2 size={14} />,
                              danger: true,
                              disabled: isBusy,
                              onClick: () => handleDelete(s),
                            },
                          ]}
                        />
                      </td>
                    </tr>
                  );
                });
              })()
            )}
          </tbody>
        </table>

        <ErpPagination
          totalItems={sources.length}
          pageSize={PAGE_SIZE}
          currentPage={Math.min(page, Math.max(1, Math.ceil(sources.length / PAGE_SIZE)))}
          onPageChange={setPage}
          itemLabel="websites"
        />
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
