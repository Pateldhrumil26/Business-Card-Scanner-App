import React from 'react';

export const SkeletonBlock: React.FC<{
  width?: string | number;
  height?: string | number;
  borderRadius?: string | number;
  style?: React.CSSProperties;
}> = ({ width = '100%', height = 14, borderRadius = 8, style }) => (
  <div
    className="skeleton"
    style={{
      width,
      height,
      borderRadius,
      flexShrink: 0,
      ...style,
    }}
  />
);

export const SkeletonCardList: React.FC<{
  count?: number;
  showAvatar?: boolean;
}> = ({ count = 4, showAvatar = true }) => (
  <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
    {Array.from({ length: count }).map((_, idx) => (
      <div
        key={idx}
        className="card"
        style={{
          padding: 16,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 14,
          flexWrap: 'wrap',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: 14, flex: 1, minWidth: 220 }}>
          {showAvatar && <SkeletonBlock width={44} height={44} borderRadius="50%" />}
          <div style={{ display: 'flex', flexDirection: 'column', gap: 8, flex: 1, maxWidth: 420 }}>
            <SkeletonBlock width="48%" height={16} />
            <SkeletonBlock width="72%" height={12} />
            <SkeletonBlock width="34%" height={11} />
          </div>
        </div>
        <div style={{ display: 'flex', gap: 8 }}>
          <SkeletonBlock width={76} height={32} borderRadius={10} />
          <SkeletonBlock width={94} height={32} borderRadius={10} />
        </div>
      </div>
    ))}
  </div>
);

export const SkeletonTableRows: React.FC<{
  rows?: number;
  cols?: number;
}> = ({ rows = 5, cols = 6 }) => (
  <>
    {Array.from({ length: rows }).map((_, r) => (
      <tr key={r} style={{ borderBottom: '1px solid var(--border)' }}>
        {Array.from({ length: cols }).map((__, c) => (
          <td key={c} style={{ padding: '14px' }}>
            <SkeletonBlock width={c === 0 ? '85%' : '65%'} height={14} />
          </td>
        ))}
      </tr>
    ))}
  </>
);
