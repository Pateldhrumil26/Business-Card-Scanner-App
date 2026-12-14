import React, { useEffect, useState } from 'react';
import { CreditCard, Download, Eye, RefreshCw, Search } from 'lucide-react';
import { useToast } from '../../../app/ToastContext';
import { AppSelect } from '../../../shared/components/AppSelect';
import { ErpActionMenu, ErpPagination } from '../../../shared/components/ErpTableControls';
import { SkeletonTableRows } from '../../../shared/components/SkeletonLoader';
import { CardDetailModal } from '../../../shared/components/CardDetailModal';
import {
  AdminDateRangePreset,
  AdminScannedCardItem,
  AdminUserSummary,
} from '../../../shared/types/admin';
import { exportContactsToXlsx, formatDateTime } from '../../../shared/utils/exportExcel';
import { fetchAllUsersDropdown } from '../../users/services/usersApi';
import { fetchAllContactsForExport, fetchScannedCards } from '../services/cardsApi';

const PAGE_SIZE = 10;

export const ScannedCardsPage: React.FC = () => {
  const { showToast } = useToast();

  const [cards, setCards] = useState<AdminScannedCardItem[]>([]);
  const [total, setTotal] = useState(0);
  const [loading, setLoading] = useState(true);
  const [exporting, setExporting] = useState(false);
  const [usersDropdown, setUsersDropdown] = useState<AdminUserSummary[]>([]);

  const [search, setSearch] = useState('');
  const [selectedUserId, setSelectedUserId] = useState('');
  const [statusFilter, setStatusFilter] = useState('all');
  const [datePreset, setDatePreset] = useState<AdminDateRangePreset>('all');
  const [customFrom, setCustomFrom] = useState('');
  const [customTo, setCustomTo] = useState('');
  const [page, setPage] = useState(1);

  const [selectedCard, setSelectedCard] = useState<AdminScannedCardItem | null>(null);

  useEffect(() => {
    fetchAllUsersDropdown()
      .then(setUsersDropdown)
      .catch(() => {});
  }, []);

  const load = async (targetPage = page) => {
    setLoading(true);
    try {
      const res = await fetchScannedCards({
        search,
        userId: selectedUserId || null,
        status: statusFilter,
        datePreset,
        customFrom,
        customTo,
        sortDescending: true,
        page: targetPage,
        pageSize: PAGE_SIZE,
      });
      setCards(res.cards);
      setTotal(res.total);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to load scanned cards.', true);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load(page);
  }, [page, selectedUserId, statusFilter, datePreset, customFrom, customTo]);

  const handleExport = async () => {
    if (exporting) return;
    setExporting(true);
    try {
      const contacts = await fetchAllContactsForExport(selectedUserId || null, {
        search,
        status: statusFilter,
        datePreset,
        customFrom,
        customTo,
      });
      if (contacts.length === 0) {
        showToast('No contacts to export.', true);
        return;
      }
      const selectedUser = usersDropdown.find((u) => u.id === selectedUserId);
      const prefix = selectedUser
        ? `ScanX_${(selectedUser.name || 'User').replace(/[^a-zA-Z0-9_-]/g, '_')}_Contacts`
        : 'ScanX_All_Contacts';
      const fileName = exportContactsToXlsx(contacts, prefix);
      showToast(`Downloaded ${fileName} (${contacts.length} contacts)`);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Export failed.', true);
    } finally {
      setExporting(false);
    }
  };

  const handleSearchSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    setPage(1);
    load(1);
  };

  const startIndex = (page - 1) * PAGE_SIZE;

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 12 }}>
        <h1 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>Scanned Cards ({total})</h1>
        <div style={{ display: 'flex', gap: 10 }}>
          <button className="btn btn-primary" onClick={handleExport} disabled={exporting}>
            <Download size={16} />
            {exporting ? 'Exporting...' : 'Export Excel (.xlsx)'}
          </button>
          <button className="btn btn-outline" onClick={() => load(page)} disabled={loading}>
            <RefreshCw size={16} /> Refresh
          </button>
        </div>
      </div>

      {/* Filters */}
      <div className="card" style={{ padding: 14, display: 'flex', flexWrap: 'wrap', gap: 12, alignItems: 'center' }}>
        <form onSubmit={handleSearchSubmit} style={{ flex: '1 1 250px', position: 'relative' }}>
          <Search
            size={16}
            color="var(--text-muted)"
            style={{ position: 'absolute', left: 12, top: '50%', transform: 'translateY(-50%)' }}
          />
          <input
            className="input"
            style={{ paddingLeft: 36 }}
            placeholder="Search person, company, phone, or user..."
            value={search}
            onChange={(e) => {
              setSearch(e.target.value);
              if (e.target.value === '') {
                setPage(1);
                fetchScannedCards({
                  search: '',
                  userId: selectedUserId || null,
                  status: statusFilter,
                  datePreset,
                  customFrom,
                  customTo,
                  sortDescending: true,
                  page: 1,
                }).then((r) => {
                  setCards(r.cards);
                  setTotal(r.total);
                });
              }
            }}
          />
        </form>

        <AppSelect
          style={{ width: 205 }}
          value={selectedUserId}
          onChange={(val) => {
            setSelectedUserId(val);
            setPage(1);
          }}
          options={[
            { value: '', label: 'All Users' },
            ...usersDropdown.map((u) => ({
              value: u.id,
              label: u.name || u.email,
            })),
          ]}
        />

        <AppSelect
          style={{ width: 155 }}
          value={statusFilter}
          onChange={(val) => {
            setStatusFilter(val);
            setPage(1);
          }}
          options={[
            { value: 'all', label: 'All Status' },
            { value: 'completed', label: 'Completed' },
            { value: 'processing', label: 'Processing' },
            { value: 'failed', label: 'Failed' },
          ]}
        />

        <AppSelect
          style={{ width: 170 }}
          value={datePreset}
          onChange={(val) => {
            setDatePreset(val as AdminDateRangePreset);
            setPage(1);
          }}
          options={[
            { value: 'all', label: 'All Time' },
            { value: 'today', label: 'Today' },
            { value: 'yesterday', label: 'Yesterday' },
            { value: 'last7Days', label: 'Last 7 Days' },
            { value: 'last30Days', label: 'Last 30 Days' },
            { value: 'custom', label: 'Custom Range' },
          ]}
        />

        {datePreset === 'custom' && (
          <div style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
            <input type="date" className="input" value={customFrom} onChange={(e) => setCustomFrom(e.target.value)} />
            <span style={{ fontSize: 12, color: 'var(--text-secondary)' }}>to</span>
            <input type="date" className="input" value={customTo} onChange={(e) => setCustomTo(e.target.value)} />
          </div>
        )}
      </div>

      {/* Cards ERP Table */}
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
              <th style={{ padding: '12px 14px' }}>Card &amp; Company</th>
              <th style={{ padding: '12px 14px' }}>Contact Info</th>
              <th style={{ padding: '12px 14px' }}>Owner</th>
              <th style={{ padding: '12px 14px' }}>Status</th>
              <th style={{ padding: '12px 14px' }}>Scanned At</th>
              <th style={{ padding: '12px 14px', textAlign: 'right', width: 72 }}>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <SkeletonTableRows rows={6} cols={7} />
            ) : cards.length === 0 ? (
              <tr>
                <td colSpan={7} style={{ padding: 36, textAlign: 'center', color: 'var(--text-secondary)' }}>
                  No scanned cards found.
                </td>
              </tr>
            ) : (
              cards.map((item, idx) => {
                const c = item.contact;
                const title = c?.personName || c?.companyName || 'Scanned Card';
                const statusClass =
                  item.processingStatus === 'completed'
                    ? 'badge-success'
                    : item.processingStatus === 'failed'
                    ? 'badge-error'
                    : 'badge-neutral';

                return (
                  <tr
                    key={item.cardId}
                    onClick={() => setSelectedCard(item)}
                    style={{ borderBottom: '1px solid var(--border-light)', cursor: 'pointer' }}
                  >
                    <td style={{ padding: '12px 14px', color: 'var(--text-muted)', fontWeight: 600 }}>
                      {startIndex + idx + 1}
                    </td>
                    <td style={{ padding: '12px 14px', minWidth: 230 }}>
                      <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                        {item.originalImage ? (
                          <img
                            src={item.originalImage}
                            alt={title}
                            style={{
                              width: 68,
                              height: 44,
                              objectFit: 'cover',
                              borderRadius: 8,
                              border: '1px solid var(--border)',
                              flexShrink: 0,
                            }}
                          />
                        ) : (
                          <div
                            style={{
                              width: 68,
                              height: 44,
                              borderRadius: 8,
                              background: 'var(--surface-variant)',
                              border: '1px solid var(--border)',
                              display: 'flex',
                              alignItems: 'center',
                              justifyContent: 'center',
                              flexShrink: 0,
                            }}
                          >
                            <CreditCard size={18} color="var(--text-muted)" />
                          </div>
                        )}
                        <div style={{ minWidth: 0 }}>
                          <div style={{ fontWeight: 700, fontSize: 13.5, color: 'var(--text-primary)' }}>
                            {title}
                          </div>
                          {c?.companyName && (
                            <div style={{ fontSize: 12, color: 'var(--text-secondary)', marginTop: 2 }}>
                              {c.companyName}
                            </div>
                          )}
                        </div>
                      </div>
                    </td>
                    <td style={{ padding: '12px 14px', color: 'var(--text-secondary)', minWidth: 180 }}>
                      {c?.phone && <div style={{ fontSize: 12.5 }}>{c.phone}</div>}
                      {c?.email && <div style={{ fontSize: 12, color: 'var(--text-muted)' }}>{c.email}</div>}
                      {c?.city && <div style={{ fontSize: 11.5, color: 'var(--text-muted)' }}>{c.city}</div>}
                      {!c?.phone && !c?.email && !c?.city && '—'}
                    </td>
                    <td style={{ padding: '12px 14px' }}>
                      <div style={{ fontWeight: 600 }}>{item.ownerName || 'User'}</div>
                      <div style={{ fontSize: 11.5, color: 'var(--text-muted)' }}>{item.ownerEmail}</div>
                    </td>
                    <td style={{ padding: '12px 14px', whiteSpace: 'nowrap' }}>
                      <span className={`badge ${statusClass}`}>
                        {item.processingStatus.charAt(0).toUpperCase() + item.processingStatus.slice(1)}
                      </span>
                    </td>
                    <td style={{ padding: '12px 14px', whiteSpace: 'nowrap', color: 'var(--text-secondary)' }}>
                      {formatDateTime(item.createdAt)}
                    </td>
                    <td
                      style={{ padding: '12px 14px', textAlign: 'right' }}
                      onClick={(e) => e.stopPropagation()}
                    >
                      <ErpActionMenu
                        openUpward={idx >= cards.length - 2 && cards.length > 2}
                        actions={[
                          {
                            label: 'View Card Details',
                            icon: <Eye size={14} />,
                            onClick: () => setSelectedCard(item),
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
          totalItems={total}
          pageSize={PAGE_SIZE}
          currentPage={page}
          onPageChange={setPage}
          itemLabel="cards"
        />
      </div>

      {selectedCard && <CardDetailModal item={selectedCard} onClose={() => setSelectedCard(null)} />}
    </div>
  );
};
