import React, { useEffect, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import { ArrowLeft, CreditCard, Download, RefreshCw } from 'lucide-react';
import { useToast } from '../../../app/ToastContext';
import { CardDetailModal } from '../../../shared/components/CardDetailModal';
import { AdminScannedCardItem, AdminUserSummary } from '../../../shared/types/admin';
import { exportContactsToXlsx, formatDateTime } from '../../../shared/utils/exportExcel';
import { fetchAllContactsForExport, fetchScannedCards } from '../../cards/services/cardsApi';
import { fetchUserDetailsById } from '../services/usersApi';

export const UserDetailsPage: React.FC = () => {
  const { userId = '' } = useParams<{ userId: string }>();
  const navigate = useNavigate();
  const { showToast } = useToast();

  const [user, setUser] = useState<AdminUserSummary | null>(null);
  const [cards, setCards] = useState<AdminScannedCardItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [exporting, setExporting] = useState(false);
  const [selectedCard, setSelectedCard] = useState<AdminScannedCardItem | null>(null);

  const loadAll = async () => {
    if (!userId) return;
    setLoading(true);
    try {
      const [userInfo, cardsRes] = await Promise.all([
        fetchUserDetailsById(userId),
        fetchScannedCards({
          search: '',
          userId,
          status: 'all',
          datePreset: 'all',
          sortDescending: true,
          page: 1,
          pageSize: 50,
        }),
      ]);
      setUser(userInfo);
      setCards(cardsRes.cards);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to load user details.', true);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadAll();
  }, [userId]);

  const handleExportUser = async () => {
    if (exporting || !userId) return;
    setExporting(true);
    try {
      const contacts = await fetchAllContactsForExport(userId);
      if (contacts.length === 0) {
        showToast('No contacts to export for this user.', true);
        return;
      }
      const fileName = exportContactsToXlsx(contacts, `ScanX_${user?.name || 'User'}_Contacts`);
      showToast(`Downloaded ${fileName}`);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Export failed.', true);
    } finally {
      setExporting(false);
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 12 }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
          <button className="btn btn-outline" style={{ padding: '8px 12px' }} onClick={() => navigate('/users')}>
            <ArrowLeft size={16} /> Back
          </button>
          <h1 style={{ margin: 0, fontSize: 21, fontWeight: 800 }}>
            {user?.name ? `User: ${user.name}` : 'User Details'}
          </h1>
        </div>

        <div style={{ display: 'flex', gap: 10 }}>
          <button className="btn btn-primary" onClick={handleExportUser} disabled={exporting}>
            <Download size={16} /> {exporting ? 'Exporting...' : 'Export Excel (.xlsx)'}
          </button>
          <button className="btn btn-outline" onClick={loadAll} disabled={loading}>
            <RefreshCw size={16} /> Refresh
          </button>
        </div>
      </div>

      {user && (
        <div className="card" style={{ padding: 18, display: 'flex', justifyContent: 'space-between', flexWrap: 'wrap', gap: 14 }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 14 }}>
            <div
              style={{
                width: 52,
                height: 52,
                borderRadius: '50%',
                background: 'var(--surface-variant)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                fontWeight: 800,
                fontSize: 18,
                color: 'var(--primary)',
                flexShrink: 0,
                overflow: 'hidden',
              }}
            >
              {user.avatarUrl ? (
                <img
                  src={user.avatarUrl}
                  alt={user.name || 'User'}
                  style={{ width: '100%', height: '100%', objectFit: 'cover' }}
                  onError={(e) => {
                    (e.currentTarget as HTMLImageElement).style.display = 'none';
                  }}
                />
              ) : (
                (user.name || user.email || 'U').charAt(0).toUpperCase()
              )}
            </div>
            <div>
              <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                <span style={{ fontSize: 18, fontWeight: 800 }}>{user.name || 'User'}</span>
                <span className={`badge ${user.isActive ? 'badge-success' : 'badge-error'}`}>
                  {user.isActive ? 'Active' : 'Inactive'}
                </span>
              </div>
              <div style={{ fontSize: 13.5, color: 'var(--text-secondary)', marginTop: 4 }}>{user.email}</div>
              {user.mobile && <div style={{ fontSize: 13, color: 'var(--text-muted)' }}>{user.mobile}</div>}
            </div>
          </div>
          <div style={{ display: 'flex', gap: 20, alignItems: 'center' }}>
            <div style={{ textAlign: 'center' }}>
              <div style={{ fontSize: 22, fontWeight: 800 }}>{user.totalCards}</div>
              <div style={{ fontSize: 12, color: 'var(--text-secondary)' }}>Scanned Cards</div>
            </div>
            <div style={{ textAlign: 'center' }}>
              <div style={{ fontSize: 22, fontWeight: 800 }}>{user.totalContacts}</div>
              <div style={{ fontSize: 12, color: 'var(--text-secondary)' }}>Saved Contacts</div>
            </div>
          </div>
        </div>
      )}

      <h2 style={{ margin: 0, fontSize: 16, fontWeight: 700 }}>Scanned Cards ({cards.length})</h2>

      <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
        {loading ? (
          <div className="card" style={{ padding: 28, textAlign: 'center', color: 'var(--text-secondary)' }}>
            Loading user cards...
          </div>
        ) : cards.length === 0 ? (
          <div className="card" style={{ padding: 28, textAlign: 'center', color: 'var(--text-secondary)' }}>
            No cards scanned by this user yet.
          </div>
        ) : (
          cards.map((item) => {
            const c = item.contact;
            const title = c?.personName || c?.companyName || 'Scanned Card';
            return (
              <div
                key={item.cardId}
                className="card"
                onClick={() => setSelectedCard(item)}
                style={{ padding: 14, cursor: 'pointer', display: 'flex', gap: 14, alignItems: 'center' }}
              >
                {item.originalImage ? (
                  <img
                    src={item.originalImage}
                    alt={title}
                    style={{ width: 88, height: 58, objectFit: 'cover', borderRadius: 8, border: '1px solid var(--border)' }}
                  />
                ) : (
                  <div
                    style={{
                      width: 88,
                      height: 58,
                      borderRadius: 8,
                      background: 'var(--surface-variant)',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                    }}
                  >
                    <CreditCard size={20} color="var(--text-muted)" />
                  </div>
                )}
                <div style={{ flex: 1 }}>
                  <div style={{ fontWeight: 700, fontSize: 15 }}>{title}</div>
                  {c?.companyName && <div style={{ fontSize: 13, color: 'var(--text-secondary)' }}>{c.companyName}</div>}
                  <div style={{ fontSize: 12, color: 'var(--text-muted)', marginTop: 4 }}>
                    {formatDateTime(item.createdAt)}
                  </div>
                </div>
              </div>
            );
          })
        )}
      </div>

      {selectedCard && <CardDetailModal item={selectedCard} onClose={() => setSelectedCard(null)} />}
    </div>
  );
};
