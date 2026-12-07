import React, { useEffect, useState } from 'react';
import { CreditCard, Download, RefreshCw, Search } from 'lucide-react';
import { useToast } from '../../../app/ToastContext';
import { CardDetailModal } from '../../../shared/components/CardDetailModal';
import {
  AdminDateRangePreset,
  AdminScannedCardItem,
  AdminUserSummary,
} from '../../../shared/types/admin';
import { exportContactsToXlsx, formatDateTime } from '../../../shared/utils/exportExcel';
import { fetchAllUsersDropdown } from '../../users/services/usersApi';
import { fetchAllContactsForExport, fetchScannedCards } from '../services/cardsApi';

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

  const totalPages = Math.max(1, Math.ceil(total / 20));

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

        <select
          className="input"
          style={{ width: 200 }}
          value={selectedUserId}
          onChange={(e) => {
            setSelectedUserId(e.target.value);
            setPage(1);
          }}
        >
          <option value="">All Users</option>
          {usersDropdown.map((u) => (
            <option key={u.id} value={u.id}>
              {u.name || u.email}
            </option>
          ))}
        </select>

        <select
          className="input"
          style={{ width: 150 }}
          value={statusFilter}
          onChange={(e) => {
            setStatusFilter(e.target.value);
            setPage(1);
          }}
        >
          <option value="all">All Status</option>
          <option value="completed">Completed</option>
          <option value="processing">Processing</option>
          <option value="failed">Failed</option>
        </select>

        <select
          className="input"
          style={{ width: 165 }}
          value={datePreset}
          onChange={(e) => {
            setDatePreset(e.target.value as AdminDateRangePreset);
            setPage(1);
          }}
        >
          <option value="all">All Time</option>
          <option value="today">Today</option>
          <option value="yesterday">Yesterday</option>
          <option value="last7Days">Last 7 Days</option>
          <option value="last30Days">Last 30 Days</option>
          <option value="custom">Custom Range</option>
        </select>

        {datePreset === 'custom' && (
          <div style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
            <input type="date" className="input" value={customFrom} onChange={(e) => setCustomFrom(e.target.value)} />
            <span style={{ fontSize: 12, color: 'var(--text-secondary)' }}>to</span>
            <input type="date" className="input" value={customTo} onChange={(e) => setCustomTo(e.target.value)} />
          </div>
        )}
      </div>

      {/* Cards List */}
      <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
        {loading ? (
          <div className="card" style={{ padding: 32, textAlign: 'center', color: 'var(--text-secondary)' }}>
            Loading scanned cards...
          </div>
        ) : cards.length === 0 ? (
          <div className="card" style={{ padding: 32, textAlign: 'center', color: 'var(--text-secondary)' }}>
            No scanned cards found.
          </div>
        ) : (
          cards.map((item) => {
            const c = item.contact;
            const title = c?.personName || c?.companyName || 'Scanned Card';
            const statusClass =
              item.processingStatus === 'completed'
                ? 'badge-success'
                : item.processingStatus === 'failed'
                ? 'badge-error'
                : 'badge-neutral';

            return (
              <div
                key={item.cardId}
                className="card"
                onClick={() => setSelectedCard(item)}
                style={{ padding: 14, cursor: 'pointer', display: 'flex', gap: 14, alignItems: 'flex-start' }}
              >
                {item.originalImage ? (
                  <img
                    src={item.originalImage}
                    alt={title}
                    style={{
                      width: 96,
                      height: 64,
                      objectFit: 'cover',
                      borderRadius: 8,
                      border: '1px solid var(--border)',
                      flexShrink: 0,
                    }}
                  />
                ) : (
                  <div
                    style={{
                      width: 96,
                      height: 64,
                      borderRadius: 8,
                      background: 'var(--surface-variant)',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      flexShrink: 0,
                    }}
                  >
                    <CreditCard size={22} color="var(--text-muted)" />
                  </div>
                )}

                <div style={{ flex: 1, minWidth: 0 }}>
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 8 }}>
                    <div style={{ fontWeight: 700, fontSize: 15 }}>{title}</div>
                    <span className={`badge ${statusClass}`}>
                      {item.processingStatus.charAt(0).toUpperCase() + item.processingStatus.slice(1)}
                    </span>
                  </div>
                  {c?.companyName && (
                    <div style={{ fontSize: 13.5, color: 'var(--text-secondary)', marginTop: 2 }}>{c.companyName}</div>
                  )}
                  <div style={{ display: 'flex', flexWrap: 'wrap', gap: 14, fontSize: 12.5, color: 'var(--text-secondary)', marginTop: 6 }}>
                    {c?.phone && <span>📞 {c.phone}</span>}
                    {c?.email && <span>✉️ {c.email}</span>}
                    {c?.city && <span>📍 {c.city}</span>}
                  </div>
                  <div
                    style={{
                      marginTop: 8,
                      paddingTop: 8,
                      borderTop: '1px solid var(--border-light)',
                      display: 'flex',
                      justifyContent: 'space-between',
                      flexWrap: 'wrap',
                      gap: 8,
                      fontSize: 12,
                      color: 'var(--text-muted)',
                    }}
                  >
                    <span>
                      👤 {item.ownerName || 'User'} ({item.ownerEmail})
                    </span>
                    <span>🕒 {formatDateTime(item.createdAt)}</span>
                  </div>
                </div>
              </div>
            );
          })
        )}
      </div>

      {totalPages > 1 && (
        <div style={{ display: 'flex', justifyContent: 'center', alignItems: 'center', gap: 12 }}>
          <button className="btn btn-outline" disabled={page <= 1} onClick={() => setPage((p) => p - 1)}>
            Previous
          </button>
          <span style={{ fontSize: 13, color: 'var(--text-secondary)' }}>
            Page {page} of {totalPages}
          </span>
          <button className="btn btn-outline" disabled={page >= totalPages} onClick={() => setPage((p) => p + 1)}>
            Next
          </button>
        </div>
      )}

      {selectedCard && <CardDetailModal item={selectedCard} onClose={() => setSelectedCard(null)} />}
    </div>
  );
};
