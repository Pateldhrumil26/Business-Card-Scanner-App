import { useEffect, useState } from 'react';
import { useParams } from 'react-router-dom';
import { supabase } from '../../shared/lib/supabase';

interface ShareResponse {
  success: boolean;
  status?: string;
  requiresExplicitConsume?: boolean;
  linkType?: string;
  title?: string;
  category?: string;
  sharedData?: Record<string, unknown>;
  expiresAt?: string | null;
  message?: string;
}

export function PublicSharePage() {
  const { token } = useParams<{ token: string }>();
  const [loading, setLoading] = useState(true);
  const [consuming, setConsuming] = useState(false);
  const [data, setData] = useState<ShareResponse | null>(null);

  useEffect(() => {
    if (!token) {
      setData({ success: false, message: 'Invalid share link.' });
      setLoading(false);
      return;
    }

    (async () => {
      try {
        const { data: res, error } = await supabase.functions.invoke('get-qr-share', {
          body: { token },
        });
        if (error) {
          setData({ success: false, message: error.message || 'Unable to load share link.' });
        } else {
          setData(res as ShareResponse);
        }
      } catch (e) {
        setData({ success: false, message: e instanceof Error ? e.message : 'Failed to load.' });
      } finally {
        setLoading(false);
      }
    })();
  }, [token]);

  async function handleConsumeOneTime() {
    if (!token) return;
    setConsuming(true);
    try {
      const { data: res, error } = await supabase.functions.invoke('consume-qr-share', {
        body: { token },
      });
      if (error) {
        setData({ success: false, message: error.message || 'Unable to view details.' });
      } else {
        setData(res as ShareResponse);
      }
    } catch (err) {
      setData({
        success: false,
        message: err instanceof Error ? err.message : 'Unable to view details.',
      });
    } finally {
      setConsuming(false);
    }
  }

  function downloadVCard(sharedData: Record<string, unknown>) {
    const clean = (val: unknown) => String(val ?? '').replace(/[\r\n]+/g, ' ').trim();
    const lines = [
      'BEGIN:VCARD',
      'VERSION:3.0',
      `FN:${clean(sharedData.full_name ?? data?.title ?? 'Contact')}`,
      sharedData.company ? `ORG:${clean(sharedData.company)}` : '',
      sharedData.designation ? `TITLE:${clean(sharedData.designation)}` : '',
      sharedData.phone ? `TEL:${clean(sharedData.phone)}` : '',
      sharedData.email ? `EMAIL:${clean(sharedData.email)}` : '',
      sharedData.website ? `URL:${clean(sharedData.website)}` : '',
      sharedData.address ? `ADR:;;${clean(sharedData.address)};;;;` : '',
      'END:VCARD',
    ].filter(Boolean);

    const blob = new Blob([lines.join('\n')], { type: 'text/vcard;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `${String(sharedData.full_name ?? 'contact').replace(/\s+/g, '_')}.vcf`;
    a.click();
    URL.revokeObjectURL(url);
  }

  return (
    <div style={{ minHeight: '100vh', background: '#f8fafc', display: 'flex', alignItems: 'center', justifyContent: 'center', padding: 20 }}>
      <div style={{ width: '100%', maxWidth: 480, background: '#fff', borderRadius: 16, border: '1px solid #e2e8f0', padding: 24, boxShadow: '0 8px 24px rgba(15,23,42,0.06)' }}>
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: 16 }}>
          <img src="/scanx-logo.png" alt="ScanX by CodnestX Business Systems" style={{ height: 36, width: 'auto', objectFit: 'contain' }} />
          <span style={{ fontSize: 12, color: '#64748b' }}>Secure Share</span>
        </div>

        {loading ? (
          <p style={{ color: '#64748b' }}>Loading shared details...</p>
        ) : !data?.success ? (
          <div>
            <h2 style={{ margin: '0 0 8px', color: '#dc2626', fontSize: 18 }}>Link Unavailable</h2>
            <p style={{ margin: 0, color: '#475569', fontSize: 14 }}>
              {data?.message || 'This share link is invalid, expired, revoked, or already used.'}
            </p>
          </div>
        ) : data.requiresExplicitConsume ? (
          <div>
            <h2 style={{ margin: '0 0 8px', color: '#0f172a', fontSize: 20 }}>{data.title || 'One-Time Share'}</h2>
            <p style={{ color: '#475569', fontSize: 14, marginBottom: 16 }}>
              This is a <strong>one-time</strong> secure link. Click below to reveal the details — once viewed, the link cannot be opened again.
            </p>
            <button
              onClick={handleConsumeOneTime}
              disabled={consuming}
              style={{ width: '100%', padding: '12px 16px', background: '#056BEB', color: '#fff', border: 'none', borderRadius: 10, fontWeight: 600, cursor: 'pointer' }}
            >
              {consuming ? 'Unlocking...' : 'View Details'}
            </button>
          </div>
        ) : (
          <div>
            <div style={{ fontSize: 11, fontWeight: 700, color: '#056BEB', textTransform: 'uppercase', marginBottom: 4 }}>
              {data.category}
            </div>
            <h2 style={{ margin: '0 0 16px', color: '#0f172a', fontSize: 20 }}>{data.title}</h2>
            <div style={{ display: 'grid', gap: 10 }}>
              {Object.entries(data.sharedData ?? {}).map(([k, v]) =>
                v ? (
                  <div key={k} style={{ padding: '10px 12px', background: '#f8fafc', borderRadius: 10, border: '1px solid #e2e8f0' }}>
                    <div style={{ fontSize: 11, color: '#64748b', textTransform: 'capitalize' }}>
                      {k.replace(/_/g, ' ')}
                    </div>
                    <div style={{ fontSize: 14, color: '#0f172a', fontWeight: 600, wordBreak: 'break-word' }}>
                      {String(v)}
                    </div>
                  </div>
                ) : null,
              )}
            </div>
            {data.sharedData &&
              Boolean(data.sharedData.full_name || data.sharedData.phone || data.sharedData.email) && (
                <button
                  type="button"
                  onClick={() => downloadVCard(data.sharedData!)}
                  style={{
                    marginTop: 16,
                    width: '100%',
                    padding: '12px 16px',
                    background: '#056BEB',
                    color: '#fff',
                    border: 'none',
                    borderRadius: 10,
                    fontWeight: 600,
                    cursor: 'pointer',
                  }}
                >
                  Save Contact (.vcf)
                </button>
              )}
          </div>
        )}
      </div>
    </div>
  );
}
