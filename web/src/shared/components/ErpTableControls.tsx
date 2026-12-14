import React, { useEffect, useState } from 'react';
import { MoreVertical } from 'lucide-react';

export interface ErpMenuAction {
  label: string;
  icon?: React.ReactNode;
  onClick: () => void;
  danger?: boolean;
  disabled?: boolean;
  hidden?: boolean;
}

export const ErpActionMenu: React.FC<{
  actions: ErpMenuAction[];
  openUpward?: boolean;
}> = ({ actions, openUpward = false }) => {
  const [open, setOpen] = useState(false);

  useEffect(() => {
    if (!open) return;
    const close = () => setOpen(false);
    document.addEventListener('mousedown', close);
    return () => document.removeEventListener('mousedown', close);
  }, [open]);

  const visibleActions = actions.filter((a) => !a.hidden);
  if (visibleActions.length === 0) return null;

  return (
    <div
      onMouseDown={(e) => e.stopPropagation()}
      style={{ position: 'relative', display: 'inline-block' }}
    >
      <button
        type="button"
        className="btn btn-outline"
        style={{
          padding: '6px 8px',
          borderRadius: 10,
          minWidth: 34,
          justifyContent: 'center',
        }}
        title="Actions"
        onClick={() => setOpen((prev) => !prev)}
      >
        <MoreVertical size={16} />
      </button>

      {open && (
        <div
          style={{
            position: 'absolute',
            right: 0,
            ...(openUpward
              ? { bottom: 'calc(100% + 6px)' }
              : { top: 'calc(100% + 6px)' }),
            minWidth: 180,
            zIndex: 70,
            background: '#FFFFFF',
            border: '1px solid var(--border)',
            borderRadius: 12,
            padding: 6,
            boxShadow: '0 14px 32px rgba(15, 23, 42, 0.14)',
            display: 'flex',
            flexDirection: 'column',
            gap: 2,
            textAlign: 'left',
          }}
        >
          {visibleActions.map((act, i) => (
            <button
              key={i}
              type="button"
              disabled={act.disabled}
              style={{
                width: '100%',
                display: 'flex',
                alignItems: 'center',
                gap: 8,
                padding: '8px 10px',
                fontSize: 13,
                fontWeight: 600,
                border: 'none',
                borderRadius: 8,
                background: 'transparent',
                color: act.danger ? 'var(--error)' : 'var(--text-primary)',
                cursor: act.disabled ? 'not-allowed' : 'pointer',
                opacity: act.disabled ? 0.5 : 1,
                textAlign: 'left',
                whiteSpace: 'nowrap',
              }}
              onClick={() => {
                if (act.disabled) return;
                setOpen(false);
                act.onClick();
              }}
            >
              {act.icon}
              <span>{act.label}</span>
            </button>
          ))}
        </div>
      )}
    </div>
  );
};

export const ErpPagination: React.FC<{
  totalItems: number;
  pageSize?: number;
  currentPage: number;
  onPageChange: (page: number) => void;
  itemLabel?: string;
}> = ({
  totalItems,
  pageSize = 10,
  currentPage,
  onPageChange,
  itemLabel = 'records',
}) => {
  if (totalItems <= 0) return null;

  const totalPages = Math.max(1, Math.ceil(totalItems / pageSize));
  const safePage = Math.min(Math.max(1, currentPage), totalPages);
  const start = (safePage - 1) * pageSize + 1;
  const end = Math.min(safePage * pageSize, totalItems);

  const pages: number[] = [];
  for (let p = 1; p <= totalPages; p++) {
    if (
      p === 1 ||
      p === totalPages ||
      (p >= safePage - 1 && p <= safePage + 1)
    ) {
      pages.push(p);
    }
  }

  return (
    <div
      style={{
        display: 'flex',
        justifyContent: 'space-between',
        alignItems: 'center',
        flexWrap: 'wrap',
        gap: 12,
        padding: '12px 16px',
        borderTop: '1px solid var(--border)',
        background: '#F8FAFC',
        fontSize: 12.5,
        color: 'var(--text-secondary)',
      }}
    >
      <div>
        Showing <strong>{start}–{end}</strong> of <strong>{totalItems}</strong> {itemLabel}
      </div>
      <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
        <button
          type="button"
          className="btn btn-outline"
          style={{ padding: '5px 10px', fontSize: 12 }}
          disabled={safePage <= 1}
          onClick={() => onPageChange(Math.max(1, safePage - 1))}
        >
          Previous
        </button>
        {pages.map((pNum, idx) => {
          const prev = pages[idx - 1];
          return (
            <React.Fragment key={pNum}>
              {prev !== undefined && pNum - prev > 1 && (
                <span style={{ padding: '0 4px', color: 'var(--text-muted)' }}>…</span>
              )}
              <button
                type="button"
                className={`btn ${pNum === safePage ? 'btn-primary' : 'btn-outline'}`}
                style={{ padding: '5px 10px', fontSize: 12, minWidth: 32 }}
                onClick={() => onPageChange(pNum)}
              >
                {pNum}
              </button>
            </React.Fragment>
          );
        })}
        <button
          type="button"
          className="btn btn-outline"
          style={{ padding: '5px 10px', fontSize: 12 }}
          disabled={safePage >= totalPages}
          onClick={() => onPageChange(Math.min(totalPages, safePage + 1))}
        >
          Next
        </button>
      </div>
    </div>
  );
};
