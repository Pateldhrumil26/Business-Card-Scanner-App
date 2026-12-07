import React, { useState } from 'react';
import { X, ZoomIn } from 'lucide-react';
import { AdminScannedCardItem } from '../types/admin';
import { formatDateTime } from '../utils/exportExcel';

interface CardDetailModalProps {
  item: AdminScannedCardItem;
  onClose: () => void;
}

export const CardDetailModal: React.FC<CardDetailModalProps> = ({ item, onClose }) => {
  const [zoomUrl, setZoomUrl] = useState<string | null>(null);
  const c = item.contact;

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div
        className="card"
        onClick={(e) => e.stopPropagation()}
        style={{
          width: '100%',
          maxWidth: 680,
          maxHeight: '90vh',
          overflowY: 'auto',
          padding: 24,
          boxShadow: '0 20px 50px rgba(15, 23, 42, 0.22)',
        }}
      >
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 16 }}>
          <h2 style={{ margin: 0, fontSize: 18, fontWeight: 800 }}>Scanned Card Details</h2>
          <button
            onClick={onClose}
            style={{ background: 'none', border: 'none', color: 'var(--text-secondary)', padding: 4 }}
          >
            <X size={20} />
          </button>
        </div>

        {/* Card Images */}
        <div style={{ display: 'grid', gridTemplateColumns: item.backImage ? '1fr 1fr' : '1fr', gap: 12, marginBottom: 16 }}>
          {item.originalImage && (
            <div
              onClick={() => setZoomUrl(item.originalImage)}
              style={{
                position: 'relative',
                borderRadius: 10,
                overflow: 'hidden',
                border: '1px solid var(--border)',
                cursor: 'pointer',
                background: 'var(--surface-variant)',
              }}
            >
              <img
                src={item.originalImage}
                alt="Front Side"
                style={{ width: '100%', height: 190, objectFit: 'cover', display: 'block' }}
              />
              <span
                style={{
                  position: 'absolute',
                  bottom: 8,
                  right: 8,
                  background: 'rgba(0,0,0,0.7)',
                  color: '#fff',
                  fontSize: 11,
                  padding: '3px 8px',
                  borderRadius: 6,
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: 4,
                }}
              >
                <ZoomIn size={12} /> Front
              </span>
            </div>
          )}
          {item.backImage && (
            <div
              onClick={() => setZoomUrl(item.backImage)}
              style={{
                position: 'relative',
                borderRadius: 10,
                overflow: 'hidden',
                border: '1px solid var(--border)',
                cursor: 'pointer',
                background: 'var(--surface-variant)',
              }}
            >
              <img
                src={item.backImage}
                alt="Back Side"
                style={{ width: '100%', height: 190, objectFit: 'cover', display: 'block' }}
              />
              <span
                style={{
                  position: 'absolute',
                  bottom: 8,
                  right: 8,
                  background: 'rgba(0,0,0,0.7)',
                  color: '#fff',
                  fontSize: 11,
                  padding: '3px 8px',
                  borderRadius: 6,
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: 4,
                }}
              >
                <ZoomIn size={12} /> Back
              </span>
            </div>
          )}
        </div>

        {/* Scan & Owner Information */}
        <div className="card" style={{ padding: 16, marginBottom: 14 }}>
          <h3 style={{ margin: '0 0 10px', fontSize: 15, fontWeight: 700 }}>Scan & Owner Information</h3>
          <InfoRow label="Scanned By" value={item.ownerName || 'User'} />
          <InfoRow label="User Email" value={item.ownerEmail} />
          <InfoRow label="Scan Date & Time" value={formatDateTime(item.createdAt)} />
        </div>

        {/* Extracted Contact Details (No Raw OCR Text Box) */}
        <div className="card" style={{ padding: 16 }}>
          <h3 style={{ margin: '0 0 10px', fontSize: 15, fontWeight: 700 }}>Extracted Contact Details</h3>
          {!c ? (
            <div style={{ fontSize: 13, color: 'var(--text-secondary)' }}>
              No linked contact record saved for this scan.
            </div>
          ) : (
            <>
              <InfoRow label="Person Name" value={c.personName} />
              <InfoRow label="Company Name" value={c.companyName} />
              <InfoRow label="Designation" value={c.designation} />
              <InfoRow label="Phone" value={c.phone} />
              <InfoRow label="Alt Phone" value={c.alternativePhone} />
              <InfoRow label="Email" value={c.email} />
              <InfoRow label="Website" value={c.website} />
              <InfoRow label="Address" value={c.address} />
              <InfoRow label="City" value={c.city} />
              <InfoRow label="State" value={c.state} />
              <InfoRow label="Country" value={c.country} />
              <InfoRow label="GST Number" value={c.gstNumber} />
              <InfoRow label="Services" value={c.servicesOffered} />
              <InfoRow label="Notes" value={c.notes} />
            </>
          )}
        </div>
      </div>

      {zoomUrl && (
        <div className="modal-backdrop" onClick={() => setZoomUrl(null)}>
          <img
            src={zoomUrl}
            alt="Zoomed Card"
            style={{ maxWidth: '92vw', maxHeight: '88vh', borderRadius: 12, boxShadow: '0 20px 60px rgba(0,0,0,0.5)' }}
          />
        </div>
      )}
    </div>
  );
};

const InfoRow: React.FC<{ label: string; value: string }> = ({ label, value }) => {
  if (!value.trim()) return null;
  return (
    <div style={{ display: 'flex', padding: '5px 0', gap: 12, fontSize: 13 }}>
      <div style={{ width: 135, color: 'var(--text-secondary)', flexShrink: 0 }}>{label}</div>
      <div style={{ fontWeight: 600, color: 'var(--text-primary)', wordBreak: 'break-word' }}>{value}</div>
    </div>
  );
};
