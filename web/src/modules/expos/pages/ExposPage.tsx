import React, { useEffect, useState } from 'react';
import { Calendar, Eye, EyeOff, Globe, MapPin, Plus, RefreshCw, Search, Trash2, X } from 'lucide-react';
import { useToast } from '../../../app/ToastContext';
import { AppDatePicker } from '../../../shared/components/AppDatePicker';
import { AppSelect } from '../../../shared/components/AppSelect';
import { ErpActionMenu, ErpPagination } from '../../../shared/components/ErpTableControls';
import { SkeletonTableRows } from '../../../shared/components/SkeletonLoader';
import {
  deleteExpoRecord,
  fetchAdminExpos,
  toggleExpoPublished,
  upsertAdminExpo,
} from '../services/exposApi';
import { ExpoRecord, INDIA_INDUSTRIES } from '../types';

const OFFICIAL_BANNER_FALLBACKS: Record<string, string> = {
  'engiexpo.com': 'https://engiexpo.com/Upload/Exhibition_BannerImage/2026/19_022107.jpg',
  'sitex.sgcci.in': 'https://sitex.sgcci.in/wp-content/uploads/2025/08/SIECC-main-banner.webp',
  'sgcci.in': 'https://sitex.sgcci.in/wp-content/uploads/2025/08/SIECC-main-banner.webp',
  'imtex.in': 'https://www.imtma.in/images/popup.webp',
  'plastivision.org': 'https://www.plastivision.org/assets/img/stats-bg-1.webp',
  'elecrama.com': 'https://elecrama.com/wp-content/uploads/2026/10/Web-Banner-with-Details-1920x580-2610.png',
  'indiatradefair.com': 'https://www.itpo.gov.in/assets/images/video-thumbnail.webp',
  'cphi.com': 'https://knect365.imgix.net/uploads/hero-india-image-2025-3bc368b00c3a435c72abeab768dc8197-3bc368b00c3a435c72abeab768dc8197.webp?auto=format&fit=max&w=1200',
  'himtex.in': 'https://himtex.in/assets/images/background/himtex-home.jpg',
};

function resolveExpoThumb(expo: ExpoRecord): string {
  let raw = (expo.banner_url || '').trim();
  if (!raw) {
    const ref = `${expo.official_website} ${expo.source_url} ${expo.organiser_website}`.toLowerCase();
    for (const [domain, img] of Object.entries(OFFICIAL_BANNER_FALLBACKS)) {
      if (ref.includes(domain)) {
        raw = img;
        break;
      }
    }
  }
  if (!raw) return '';
  if (raw.includes('.supabase.co/') || raw.includes('wsrv.nl/')) return raw;
  return `https://wsrv.nl/?url=${encodeURIComponent(raw)}&w=240&h=150&fit=cover&output=jpg`;
}

const PAGE_SIZE = 10;

export const ExposPage: React.FC = () => {
  const { showToast } = useToast();
  const [expos, setExpos] = useState<ExpoRecord[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [industryFilter, setIndustryFilter] = useState('all');
  const [statusFilter, setStatusFilter] = useState<'active' | 'hidden'>('active');
  const [page, setPage] = useState(1);
  const [showModal, setShowModal] = useState(false);
  const [saving, setSaving] = useState(false);

  const [form, setForm] = useState<Partial<ExpoRecord>>({
    industry: INDIA_INDUSTRIES[0],
    country: 'India',
    timezone: 'Asia/Kolkata',
    is_published: true,
    verification_status: 'verified',
  });

  const load = async () => {
    setLoading(true);
    try {
      setExpos(await fetchAdminExpos());
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to load India expos.', true);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, []);

  const activeExposCount = expos.filter((e) => e.is_published).length;
  const hiddenExposCount = expos.length - activeExposCount;

  const filtered = expos.filter((e) => {
    if (statusFilter === 'active' && !e.is_published) return false;
    if (statusFilter === 'hidden' && e.is_published) return false;
    if (industryFilter !== 'all' && e.industry !== industryFilter) return false;
    const q = search.trim().toLowerCase();
    if (!q) return true;
    return (
      e.name.toLowerCase().includes(q) ||
      e.city.toLowerCase().includes(q) ||
      e.state.toLowerCase().includes(q) ||
      e.industry.toLowerCase().includes(q)
    );
  });

  const totalPages = Math.max(1, Math.ceil(filtered.length / PAGE_SIZE));
  const safePage = Math.min(page, totalPages);
  const startIndex = (safePage - 1) * PAGE_SIZE;
  const paginatedExpos = filtered.slice(startIndex, startIndex + PAGE_SIZE);

  const handleSave = async (ev: React.FormEvent) => {
    ev.preventDefault();
    if (!form.name?.trim() || !form.start_date || !form.city?.trim()) {
      showToast('Expo Name, Start Date, and City are required.', true);
      return;
    }
    if (form.end_date && form.end_date < form.start_date) {
      showToast('End Date cannot be earlier than Start Date.', true);
      return;
    }
    setSaving(true);
    try {
      await upsertAdminExpo(form);
      showToast('Expo saved & synced to user phone app!');
      setShowModal(false);
      await load();
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to save expo.', true);
    } finally {
      setSaving(false);
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 12 }}>
        <div>
          <h1 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>Live India Expos ({expos.length})</h1>
          <div style={{ fontSize: 13, color: 'var(--text-secondary)', marginTop: 3 }}>
            All India business expos currently stored in Supabase and shown in the mobile application.
          </div>
        </div>

        <div style={{ display: 'flex', gap: 8 }}>
          <button className="btn btn-outline" onClick={load} disabled={loading}>
            <RefreshCw size={15} /> Refresh
          </button>
          <button
            className="btn btn-primary"
            onClick={() => {
              setForm({
                industry: INDIA_INDUSTRIES[0],
                country: 'India',
                timezone: 'Asia/Kolkata',
                start_date: new Date().toISOString().slice(0, 10),
                end_date: new Date().toISOString().slice(0, 10),
                is_published: true,
                verification_status: 'verified',
              });
              setShowModal(true);
            }}
          >
            <Plus size={16} /> Add Expo
          </button>
        </div>
      </div>

      <div className="card" style={{ padding: 14, display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 12 }}>
        <div style={{ display: 'flex', gap: 10, flex: '1 1 320px', flexWrap: 'wrap', alignItems: 'center' }}>
          <div style={{ position: 'relative', flex: '1 1 240px', maxWidth: 380 }}>
            <Search
              size={15}
              color="var(--text-muted)"
              style={{ position: 'absolute', left: 12, top: '50%', transform: 'translateY(-50%)' }}
            />
            <input
              className="input"
              style={{ paddingLeft: 36 }}
              placeholder="Search India expos by name, city, state, industry..."
              value={search}
              onChange={(e) => {
                setSearch(e.target.value);
                setPage(1);
              }}
            />
          </div>
          <AppSelect
            style={{ width: 220 }}
            value={industryFilter}
            onChange={(val) => {
              setIndustryFilter(val);
              setPage(1);
            }}
            options={[
              { value: 'all', label: 'All Industries' },
              ...INDIA_INDUSTRIES.map((i) => ({ value: i, label: i })),
            ]}
          />
        </div>
        <div style={{ display: 'flex', gap: 8 }}>
          <button
            type="button"
            className={`btn ${statusFilter === 'active' ? 'btn-primary' : 'btn-outline'}`}
            style={{ padding: '8px 14px', fontSize: 12.5 }}
            onClick={() => {
              setStatusFilter('active');
              setPage(1);
            }}
          >
            Active / Live ({activeExposCount})
          </button>
          <button
            type="button"
            className={`btn ${statusFilter === 'hidden' ? 'btn-primary' : 'btn-outline'}`}
            style={{ padding: '8px 14px', fontSize: 12.5 }}
            onClick={() => {
              setStatusFilter('hidden');
              setPage(1);
            }}
          >
            Deactivated / Hidden ({hiddenExposCount})
          </button>
        </div>
      </div>

      <div className="card" style={{ overflowX: 'auto' }}>
        <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13 }}>
          <thead>
            <tr style={{ borderBottom: '1px solid var(--border)', textAlign: 'left', color: 'var(--text-secondary)', background: '#F8FAFC' }}>
              <th style={{ padding: '12px 14px', width: 44 }}>#</th>
              <th style={{ padding: '12px 14px' }}>Expo</th>
              <th style={{ padding: '12px 14px' }}>Industry</th>
              <th style={{ padding: '12px 14px' }}>Event Dates</th>
              <th style={{ padding: '12px 14px' }}>Venue &amp; City</th>
              <th style={{ padding: '12px 14px' }}>Status</th>
              <th style={{ padding: '12px 14px', textAlign: 'right' }}>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading && expos.length === 0 ? (
              <SkeletonTableRows rows={6} cols={7} />
            ) : paginatedExpos.length === 0 ? (
              <tr>
                <td colSpan={7} style={{ padding: 28, textAlign: 'center', color: 'var(--text-secondary)' }}>
                  No matching expos found.
                </td>
              </tr>
            ) : (
              paginatedExpos.map((expo, idx) => {
                const thumb = resolveExpoThumb(expo);
                const website = expo.source_url || expo.official_website;
                return (
                  <tr key={expo.id} style={{ borderBottom: '1px solid var(--border)' }}>
                    <td style={{ padding: '12px 14px', color: 'var(--text-muted)', fontWeight: 600 }}>
                      {startIndex + idx + 1}
                    </td>
                    <td style={{ padding: '12px 14px', minWidth: 260 }}>
                      <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                        {thumb ? (
                          <img
                            src={thumb}
                            alt={expo.name}
                            style={{
                              width: 64,
                              height: 44,
                              borderRadius: 8,
                              objectFit: 'cover',
                              border: '1px solid var(--border)',
                              flexShrink: 0,
                            }}
                          />
                        ) : (
                          <div
                            style={{
                              width: 64,
                              height: 44,
                              borderRadius: 8,
                              background: '#F1F5F9',
                              border: '1px solid var(--border)',
                              display: 'flex',
                              alignItems: 'center',
                              justifyContent: 'center',
                              color: 'var(--text-muted)',
                              flexShrink: 0,
                            }}
                          >
                            <Globe size={16} />
                          </div>
                        )}
                        <div style={{ minWidth: 0 }}>
                          <div style={{ fontWeight: 700, fontSize: 13.5, color: 'var(--text-primary)' }}>
                            {expo.name}
                          </div>
                          {website && (
                            <a
                              href={website}
                              target="_blank"
                              rel="noreferrer"
                              style={{
                                fontSize: 11.5,
                                color: 'var(--brand-blue)',
                                display: 'inline-flex',
                                alignItems: 'center',
                                gap: 4,
                                textDecoration: 'none',
                                marginTop: 2,
                              }}
                            >
                              <Globe size={11} /> {website.replace(/^https?:\/\//, '').slice(0, 42)}
                            </a>
                          )}
                        </div>
                      </div>
                    </td>
                    <td style={{ padding: '12px 14px', whiteSpace: 'nowrap' }}>
                      <span className="badge badge-blue">{expo.industry}</span>
                    </td>
                    <td style={{ padding: '12px 14px', whiteSpace: 'nowrap', color: 'var(--text-secondary)' }}>
                      <span style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}>
                        <Calendar size={13} /> {expo.start_date} → {expo.end_date}
                      </span>
                    </td>
                    <td style={{ padding: '12px 14px', color: 'var(--text-secondary)', maxWidth: 240 }}>
                      <span style={{ display: 'inline-flex', alignItems: 'flex-start', gap: 5 }}>
                        <MapPin size={13} style={{ marginTop: 2, flexShrink: 0 }} />
                        <span>{[expo.venue_name, expo.city, expo.state].filter(Boolean).join(', ')}</span>
                      </span>
                    </td>
                    <td style={{ padding: '12px 14px', whiteSpace: 'nowrap' }}>
                      <span className={`badge ${expo.is_published ? 'badge-success' : 'badge-neutral'}`}>
                        {expo.is_published ? 'Published' : 'Hidden'}
                      </span>
                    </td>
                    <td style={{ padding: '12px 14px', textAlign: 'right' }}>
                      <ErpActionMenu
                        openUpward={idx >= paginatedExpos.length - 2 && paginatedExpos.length > 2}
                        actions={[
                          {
                            label: 'Edit Expo',
                            icon: <Eye size={14} />,
                            onClick: () => {
                              setForm({ ...expo });
                              setShowModal(true);
                            },
                          },
                          {
                            label: expo.is_published ? 'Hide Expo' : 'Publish Expo',
                            icon: expo.is_published ? <EyeOff size={14} /> : <Eye size={14} />,
                            onClick: async () => {
                              try {
                                await toggleExpoPublished(expo.id, !expo.is_published);
                                showToast(expo.is_published ? 'Hidden from phone app' : 'Published to phone app');
                                await load();
                              } catch (err) {
                                showToast(err instanceof Error ? err.message : 'Failed to update expo status.', true);
                              }
                            },
                          },
                          {
                            label: 'Delete Expo',
                            icon: <Trash2 size={14} />,
                            danger: true,
                            onClick: async () => {
                              if (!window.confirm(`Delete "${expo.name}"?`)) return;
                              try {
                                await deleteExpoRecord(expo.id);
                                showToast('Expo deleted');
                                await load();
                              } catch (err) {
                                showToast(err instanceof Error ? err.message : 'Failed to delete expo.', true);
                              }
                            },
                          },
                        ]}
                      />
                    </td>
                  </tr>
                );
              })
            )}
          </tbody>
        </table>

        <ErpPagination
          totalItems={filtered.length}
          pageSize={PAGE_SIZE}
          currentPage={safePage}
          onPageChange={setPage}
          itemLabel="expos"
        />
      </div>

      {showModal && (
        <div className="modal-backdrop" onClick={() => !saving && setShowModal(false)}>
          <div className="modal-panel" style={{ maxWidth: 520 }} onClick={(e) => e.stopPropagation()}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 14 }}>
              <h2 style={{ margin: 0, fontSize: 18, fontWeight: 800 }}>Add India Business Expo</h2>
              <button type="button" onClick={() => !saving && setShowModal(false)} style={{ border: 'none', background: 'transparent' }}>
                <X size={18} />
              </button>
            </div>

            <form onSubmit={handleSave} style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
              <input
                className="input"
                placeholder="Expo Name *"
                value={form.name ?? ''}
                onChange={(e) => setForm((p) => ({ ...p, name: e.target.value }))}
                required
              />
              <AppSelect
                style={{ width: '100%' }}
                value={form.industry ?? INDIA_INDUSTRIES[0]}
                onChange={(val) => setForm((p) => ({ ...p, industry: val }))}
                options={INDIA_INDUSTRIES.map((i) => ({ value: i, label: i }))}
              />
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
                <div>
                  <label style={{ fontSize: 12, fontWeight: 600, display: 'block', marginBottom: 4 }}>Start Date *</label>
                  <AppDatePicker
                    style={{ width: '100%' }}
                    value={form.start_date ?? ''}
                    onChange={(val) => setForm((p) => ({ ...p, start_date: val }))}
                    placeholder="Start date"
                    required
                  />
                </div>
                <div>
                  <label style={{ fontSize: 12, fontWeight: 600, display: 'block', marginBottom: 4 }}>End Date *</label>
                  <AppDatePicker
                    style={{ width: '100%' }}
                    value={form.end_date ?? ''}
                    onChange={(val) => setForm((p) => ({ ...p, end_date: val }))}
                    placeholder="End date"
                    required
                  />
                </div>
              </div>
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
                <input
                  className="input"
                  placeholder="City * (e.g. Ahmedabad)"
                  value={form.city ?? ''}
                  onChange={(e) => setForm((p) => ({ ...p, city: e.target.value }))}
                  required
                />
                <input
                  className="input"
                  placeholder="State (e.g. Gujarat)"
                  value={form.state ?? ''}
                  onChange={(e) => setForm((p) => ({ ...p, state: e.target.value }))}
                />
              </div>
              <input
                className="input"
                placeholder="Venue Name"
                value={form.venue_name ?? ''}
                onChange={(e) => setForm((p) => ({ ...p, venue_name: e.target.value }))}
              />
              <input
                className="input"
                placeholder="Official Website URL (https://...)"
                value={form.official_website ?? ''}
                onChange={(e) => setForm((p) => ({ ...p, official_website: e.target.value }))}
              />
              <input
                className="input"
                placeholder="Banner Photo URL (https://...)"
                value={form.banner_url ?? ''}
                onChange={(e) => setForm((p) => ({ ...p, banner_url: e.target.value }))}
              />
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 8, marginTop: 8 }}>
                <button type="button" className="btn btn-outline" onClick={() => setShowModal(false)}>Cancel</button>
                <button type="submit" className="btn btn-primary" disabled={saving}>
                  {saving ? 'Saving...' : 'Save & Publish'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};
