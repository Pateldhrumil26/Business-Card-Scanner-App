import * as XLSX from 'xlsx';
import { ContactRecord } from '../types/admin';

function formatTimestamp(iso: string | null): string {
  if (!iso) return '';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  return d.toLocaleString('en-IN', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  });
}

export function exportContactsToXlsx(contacts: ContactRecord[], prefix = 'ScanX_Contacts'): string {
  const rows = contacts.map((c, idx) => ({
    'Sr No': idx + 1,
    'Person Name': c.personName,
    'Company Name': c.companyName,
    'Designation': c.designation,
    'Phone': c.phone,
    'Alternative Phone': c.alternativePhone,
    'Email': c.email,
    'Website': c.website,
    'Address': c.address,
    'City': c.city,
    'State': c.state,
    'Country': c.country,
    'GST Number': c.gstNumber,
    'Services': c.servicesOffered,
    'Notes': c.notes,
    'Created At': formatTimestamp(c.createdAt),
  }));

  const worksheet = XLSX.utils.json_to_sheet(rows);
  const workbook = XLSX.utils.book_new();
  XLSX.utils.book_append_sheet(workbook, worksheet, 'Contacts');

  const now = new Date();
  const pad = (n: number) => String(n).padStart(2, '0');
  const stamp = `${now.getFullYear()}${pad(now.getMonth() + 1)}${pad(now.getDate())}_${pad(now.getHours())}${pad(now.getMinutes())}${pad(now.getSeconds())}`;
  const fileName = `${prefix}_${stamp}.xlsx`;

  XLSX.writeFile(workbook, fileName);
  return fileName;
}

export function generateTempPassword(length = 6): string {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789';
  const arr = new Uint8Array(length);
  crypto.getRandomValues(arr);
  return Array.from(arr, (b) => chars[b % chars.length]).join('');
}

export function formatDateShort(iso: string | null): string {
  if (!iso) return '—';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '—';
  return d.toLocaleDateString('en-IN', { day: '2-digit', month: 'short', year: 'numeric' });
}

export function formatDateTime(iso: string | null): string {
  if (!iso) return '—';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '—';
  return d.toLocaleString('en-IN', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  });
}

export function resolveDateRange(
  preset: 'all' | 'today' | 'yesterday' | 'last7Days' | 'last30Days' | 'custom',
  customFrom?: string,
  customTo?: string,
): { start: string; end: string } | null {
  const now = new Date();
  const startOfToday = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const endOfToday = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 23, 59, 59, 999);

  if (preset === 'all') return null;
  if (preset === 'today') {
    return { start: startOfToday.toISOString(), end: endOfToday.toISOString() };
  }
  if (preset === 'yesterday') {
    const yStart = new Date(startOfToday);
    yStart.setDate(yStart.getDate() - 1);
    const yEnd = new Date(yStart);
    yEnd.setHours(23, 59, 59, 999);
    return { start: yStart.toISOString(), end: yEnd.toISOString() };
  }
  if (preset === 'last7Days') {
    const start = new Date(startOfToday);
    start.setDate(start.getDate() - 6);
    return { start: start.toISOString(), end: endOfToday.toISOString() };
  }
  if (preset === 'last30Days') {
    const start = new Date(startOfToday);
    start.setDate(start.getDate() - 29);
    return { start: start.toISOString(), end: endOfToday.toISOString() };
  }
  if (preset === 'custom' && customFrom && customTo) {
    const s = new Date(`${customFrom}T00:00:00`);
    const e = new Date(`${customTo}T23:59:59.999`);
    return { start: s.toISOString(), end: e.toISOString() };
  }
  return null;
}
