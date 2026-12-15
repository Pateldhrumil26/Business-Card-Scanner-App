import React, { useEffect, useRef, useState } from 'react';
import { Calendar as CalendarIcon, ChevronLeft, ChevronRight, X } from 'lucide-react';

interface AppDatePickerProps {
  value: string; // YYYY-MM-DD or ''
  onChange: (value: string) => void;
  placeholder?: string;
  required?: boolean;
  style?: React.CSSProperties;
}

const WEEKDAYS = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];
const MONTHS = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

function parseYmd(ymd: string): Date | null {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(ymd)) return null;
  const [y, m, d] = ymd.split('-').map(Number);
  const dt = new Date(y, m - 1, d);
  return Number.isNaN(dt.getTime()) ? null : dt;
}

function toYmd(d: Date): string {
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}

function formatDisplay(ymd: string): string {
  const dt = parseYmd(ymd);
  if (!dt) return '';
  return `${String(dt.getDate()).padStart(2, '0')} ${MONTHS[dt.getMonth()]} ${dt.getFullYear()}`;
}

export const AppDatePicker: React.FC<AppDatePickerProps> = ({
  value,
  onChange,
  placeholder = 'Select date',
  required = false,
  style,
}) => {
  const rootRef = useRef<HTMLDivElement | null>(null);
  const [open, setOpen] = useState(false);
  const [openUpward, setOpenUpward] = useState(false);

  const selectedDate = parseYmd(value);
  const today = new Date();
  const [viewYear, setViewYear] = useState<number>(
    selectedDate?.getFullYear() ?? today.getFullYear(),
  );
  const [viewMonth, setViewMonth] = useState<number>(
    selectedDate?.getMonth() ?? today.getMonth(),
  );

  useEffect(() => {
    if (selectedDate) {
      setViewYear(selectedDate.getFullYear());
      setViewMonth(selectedDate.getMonth());
    }
  }, [value]);

  useEffect(() => {
    if (!open) return;
    const handleClickOutside = (e: MouseEvent) => {
      if (rootRef.current && !rootRef.current.contains(e.target as Node)) {
        setOpen(false);
      }
    };
    document.addEventListener('mousedown', handleClickOutside);
    return () => document.removeEventListener('mousedown', handleClickOutside);
  }, [open]);

  const toggleOpen = () => {
    if (!open && rootRef.current) {
      const rect = rootRef.current.getBoundingClientRect();
      setOpenUpward(window.innerHeight - rect.bottom < 290 && rect.top > 290);
    }
    setOpen((o) => !o);
  };

  const prevMonth = () => {
    if (viewMonth === 0) {
      setViewMonth(11);
      setViewYear((y) => y - 1);
    } else {
      setViewMonth((m) => m - 1);
    }
  };

  const nextMonth = () => {
    if (viewMonth === 11) {
      setViewMonth(0);
      setViewYear((y) => y + 1);
    } else {
      setViewMonth((m) => m + 1);
    }
  };

  const firstDayOfMonth = new Date(viewYear, viewMonth, 1).getDay();
  const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
  const daysInPrevMonth = new Date(viewYear, viewMonth, 0).getDate();

  const cells: Array<{ day: number; offset: -1 | 0 | 1 }> = [];
  for (let i = firstDayOfMonth - 1; i >= 0; i--) {
    cells.push({ day: daysInPrevMonth - i, offset: -1 });
  }
  for (let d = 1; d <= daysInMonth; d++) {
    cells.push({ day: d, offset: 0 });
  }
  while (cells.length % 7 !== 0) {
    cells.push({ day: cells.length - (firstDayOfMonth + daysInMonth) + 1, offset: 1 });
  }

  const todayYmd = toYmd(today);

  return (
    <div
      ref={rootRef}
      style={{ position: 'relative', display: 'inline-block', minWidth: 155, ...style }}
    >
      <button
        type="button"
        onClick={toggleOpen}
        className="input"
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 8,
          width: '100%',
          cursor: 'pointer',
          background: '#FFFFFF',
          textAlign: 'left',
          paddingRight: value && !required ? 8 : 10,
        }}
      >
        <span
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: 7,
            color: value ? 'var(--text-primary)' : 'var(--text-muted)',
            fontSize: 13,
            fontWeight: value ? 600 : 400,
            whiteSpace: 'nowrap',
          }}
        >
          <CalendarIcon size={14} color="var(--text-muted)" />
          {value ? formatDisplay(value) : placeholder}
        </span>

        {value && !required && (
          <span
            role="button"
            tabIndex={-1}
            title="Clear date"
            onClick={(e) => {
              e.stopPropagation();
              onChange('');
              setOpen(false);
            }}
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              justifyContent: 'center',
              width: 18,
              height: 18,
              borderRadius: '50%',
              color: 'var(--text-muted)',
            }}
          >
            <X size={12} />
          </span>
        )}
      </button>

      {open && (
        <div
          style={{
            position: 'absolute',
            left: 0,
            ...(openUpward ? { bottom: 'calc(100% + 6px)' } : { top: 'calc(100% + 6px)' }),
            width: 256,
            zIndex: 120,
            background: '#FFFFFF',
            border: '1px solid var(--border)',
            borderRadius: 12,
            padding: 10,
            boxShadow: '0 14px 32px rgba(15, 23, 42, 0.14)',
          }}
        >
          {/* Month & Year Header */}
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              marginBottom: 8,
            }}
          >
            <button
              type="button"
              onClick={prevMonth}
              style={{
                border: '1px solid var(--border)',
                background: '#F8FAFC',
                borderRadius: 7,
                width: 26,
                height: 26,
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                cursor: 'pointer',
                color: 'var(--text-secondary)',
              }}
            >
              <ChevronLeft size={14} />
            </button>
            <div style={{ fontWeight: 700, fontSize: 13, color: 'var(--text-primary)' }}>
              {MONTHS[viewMonth]} {viewYear}
            </div>
            <button
              type="button"
              onClick={nextMonth}
              style={{
                border: '1px solid var(--border)',
                background: '#F8FAFC',
                borderRadius: 7,
                width: 26,
                height: 26,
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                cursor: 'pointer',
                color: 'var(--text-secondary)',
              }}
            >
              <ChevronRight size={14} />
            </button>
          </div>

          {/* Weekday Headers */}
          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(7, 1fr)',
              gap: 2,
              marginBottom: 4,
              textAlign: 'center',
              fontSize: 11,
              fontWeight: 700,
              color: 'var(--text-muted)',
            }}
          >
            {WEEKDAYS.map((w) => (
              <div key={w} style={{ padding: '2px 0' }}>
                {w}
              </div>
            ))}
          </div>

          {/* Days Grid */}
          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(7, 1fr)',
              gap: 2,
            }}
          >
            {cells.map((cell, idx) => {
              const dt = new Date(viewYear, viewMonth + cell.offset, cell.day);
              const ymd = toYmd(dt);
              const isSelected = ymd === value;
              const isToday = ymd === todayYmd;
              const isOutside = cell.offset !== 0;

              return (
                <button
                  key={idx}
                  type="button"
                  onClick={() => {
                    onChange(ymd);
                    setOpen(false);
                  }}
                  style={{
                    height: 28,
                    borderRadius: 7,
                    border: isToday && !isSelected ? '1px solid var(--brand-blue)' : 'none',
                    background: isSelected ? 'var(--brand-blue)' : 'transparent',
                    color: isSelected
                      ? '#FFFFFF'
                      : isOutside
                      ? 'var(--text-muted)'
                      : 'var(--text-primary)',
                    fontSize: 12,
                    fontWeight: isSelected || isToday ? 700 : 500,
                    cursor: 'pointer',
                    opacity: isOutside ? 0.45 : 1,
                  }}
                >
                  {cell.day}
                </button>
              );
            })}
          </div>

          {/* Footer */}
          <div
            style={{
              display: 'flex',
              justifyContent: 'space-between',
              alignItems: 'center',
              marginTop: 8,
              paddingTop: 8,
              borderTop: '1px solid var(--border-light)',
            }}
          >
            {!required ? (
              <button
                type="button"
                onClick={() => {
                  onChange('');
                  setOpen(false);
                }}
                style={{
                  border: 'none',
                  background: 'transparent',
                  color: 'var(--text-secondary)',
                  fontSize: 12,
                  fontWeight: 600,
                  cursor: 'pointer',
                }}
              >
                Clear
              </button>
            ) : (
              <span />
            )}
            <button
              type="button"
              onClick={() => {
                onChange(todayYmd);
                setViewYear(today.getFullYear());
                setViewMonth(today.getMonth());
                setOpen(false);
              }}
              style={{
                border: 'none',
                background: 'transparent',
                color: 'var(--brand-blue)',
                fontSize: 12,
                fontWeight: 700,
                cursor: 'pointer',
              }}
            >
              Today
            </button>
          </div>
        </div>
      )}
    </div>
  );
};
