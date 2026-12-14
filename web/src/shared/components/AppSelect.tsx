import React, { useEffect, useRef, useState } from 'react';
import { Check, ChevronDown } from 'lucide-react';

export interface AppSelectOption {
  value: string;
  label: string;
  subtitle?: string;
  badge?: string;
  badgeVariant?: 'blue' | 'success' | 'neutral';
}

interface AppSelectProps {
  value: string;
  onChange: (value: string) => void;
  options: AppSelectOption[];
  placeholder?: string;
  icon?: React.ReactNode;
  compact?: boolean;
  style?: React.CSSProperties;
  disabled?: boolean;
}

export const AppSelect: React.FC<AppSelectProps> = ({
  value,
  onChange,
  options,
  placeholder = 'Select...',
  icon,
  compact = true,
  style,
  disabled = false,
}) => {
  const [open, setOpen] = useState(false);
  const containerRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    const handleOutside = (ev: MouseEvent) => {
      if (containerRef.current && !containerRef.current.contains(ev.target as Node)) {
        setOpen(false);
      }
    };
    document.addEventListener('mousedown', handleOutside);
    return () => document.removeEventListener('mousedown', handleOutside);
  }, []);

  const selected = options.find((o) => o.value === value) ?? null;

  return (
    <div
      ref={containerRef}
      style={{
        position: 'relative',
        minWidth: compact ? 150 : 220,
        ...style,
      }}
    >
      <button
        type="button"
        disabled={disabled}
        onClick={() => !disabled && setOpen((prev) => !prev)}
        style={{
          width: '100%',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 10,
          padding: compact ? '8px 12px' : '10px 14px',
          minHeight: compact ? 38 : 48,
          borderRadius: 12,
          border: open ? '1.5px solid var(--primary)' : '1px solid var(--border)',
          background: disabled ? '#F9FAFB' : '#FFFFFF',
          cursor: disabled ? 'not-allowed' : 'pointer',
          boxShadow: open
            ? '0 0 0 3px rgba(37, 99, 235, 0.12)'
            : '0 1px 2px rgba(15, 23, 42, 0.04)',
          transition: 'all 0.15s ease',
          textAlign: 'left',
          opacity: disabled ? 0.7 : 1,
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: 10, minWidth: 0, flex: 1 }}>
          {icon && (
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
              {icon}
            </div>
          )}
          <div style={{ minWidth: 0, flex: 1 }}>
            <div
              style={{
                fontWeight: compact ? 600 : 700,
                fontSize: compact ? 13 : 14,
                color: selected ? 'var(--text-primary)' : 'var(--text-muted)',
                whiteSpace: 'nowrap',
                overflow: 'hidden',
                textOverflow: 'ellipsis',
                display: 'flex',
                alignItems: 'center',
                gap: 8,
              }}
            >
              <span style={{ overflow: 'hidden', textOverflow: 'ellipsis' }}>
                {selected ? selected.label : placeholder}
              </span>
              {selected?.badge && !compact && (
                <span
                  className={`badge ${
                    selected.badgeVariant === 'success'
                      ? 'badge-success'
                      : selected.badgeVariant === 'neutral'
                      ? 'badge-neutral'
                      : 'badge-blue'
                  }`}
                  style={{ fontSize: 11, flexShrink: 0 }}
                >
                  {selected.badge}
                </span>
              )}
            </div>
            {selected?.subtitle && !compact && (
              <div
                style={{
                  fontSize: 11.5,
                  color: 'var(--text-secondary)',
                  marginTop: 1,
                  whiteSpace: 'nowrap',
                  overflow: 'hidden',
                  textOverflow: 'ellipsis',
                }}
              >
                {selected.subtitle}
              </div>
            )}
          </div>
        </div>
        <ChevronDown
          size={16}
          color="var(--text-secondary)"
          style={{
            transform: open ? 'rotate(180deg)' : 'rotate(0deg)',
            transition: 'transform 0.15s ease',
            flexShrink: 0,
          }}
        />
      </button>

      {open && (
        <div
          style={{
            position: 'absolute',
            top: 'calc(100% + 6px)',
            left: 0,
            minWidth: '100%',
            maxHeight: 260,
            overflowY: 'auto',
            zIndex: 60,
            background: '#FFFFFF',
            border: '1px solid var(--border)',
            borderRadius: 14,
            padding: 6,
            boxShadow: '0 14px 32px rgba(15, 23, 42, 0.14)',
            display: 'flex',
            flexDirection: 'column',
            gap: 3,
          }}
        >
          {options.length === 0 ? (
            <div style={{ padding: '10px 12px', fontSize: 12.5, color: 'var(--text-secondary)' }}>
              No options available
            </div>
          ) : (
            options.map((opt) => {
              const isSelected = opt.value === value;
              return (
                <button
                  key={opt.value}
                  type="button"
                  onClick={() => {
                    onChange(opt.value);
                    setOpen(false);
                  }}
                  style={{
                    width: '100%',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    gap: 10,
                    padding: compact ? '8px 10px' : '10px 12px',
                    borderRadius: 10,
                    border: 'none',
                    background: isSelected ? '#EFF6FF' : 'transparent',
                    cursor: 'pointer',
                    textAlign: 'left',
                  }}
                >
                  <div style={{ minWidth: 0, flex: 1 }}>
                    <div
                      style={{
                        fontWeight: isSelected ? 700 : 600,
                        fontSize: compact ? 13 : 13.5,
                        color: isSelected ? 'var(--primary)' : 'var(--text-primary)',
                        whiteSpace: 'nowrap',
                        overflow: 'hidden',
                        textOverflow: 'ellipsis',
                      }}
                    >
                      {opt.label}
                    </div>
                    {opt.subtitle && (
                      <div style={{ fontSize: 11.5, color: 'var(--text-secondary)' }}>
                        {opt.subtitle}
                      </div>
                    )}
                  </div>
                  <div style={{ display: 'flex', alignItems: 'center', gap: 6, flexShrink: 0 }}>
                    {opt.badge && (
                      <span
                        className={`badge ${
                          opt.badgeVariant === 'success'
                            ? 'badge-success'
                            : opt.badgeVariant === 'neutral'
                            ? 'badge-neutral'
                            : 'badge-blue'
                        }`}
                        style={{ fontSize: 10.5 }}
                      >
                        {opt.badge}
                      </span>
                    )}
                    {isSelected && <Check size={15} color="var(--primary)" />}
                  </div>
                </button>
              );
            })
          )}
        </div>
      )}
    </div>
  );
};
