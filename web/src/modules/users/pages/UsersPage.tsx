import React, { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Eye,
  EyeOff,
  Mail,
  Pencil,
  RefreshCw,
  Search,
  UserCheck,
  UserPlus,
  UserX,
} from 'lucide-react';
import { useToast } from '../../../app/ToastContext';
import { AdminDateRangePreset, AdminUserSummary } from '../../../shared/types/admin';
import { formatDateShort, formatDateTime, generateTempPassword } from '../../../shared/utils/exportExcel';
import {
  createUser,
  fetchUsers,
  resendUserCredentials,
  toggleUserStatus,
  updateUser,
} from '../services/usersApi';

export const UsersPage: React.FC = () => {
  const navigate = useNavigate();
  const { showToast } = useToast();

  const [users, setUsers] = useState<AdminUserSummary[]>([]);
  const [total, setTotal] = useState(0);
  const [loading, setLoading] = useState(true);
  const [mutating, setMutating] = useState(false);

  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('all');
  const [datePreset, setDatePreset] = useState<AdminDateRangePreset>('all');
  const [customFrom, setCustomFrom] = useState('');
  const [customTo, setCustomTo] = useState('');
  const [page, setPage] = useState(1);

  const [createOpen, setCreateOpen] = useState(false);
  const [cName, setCName] = useState('');
  const [cEmail, setCEmail] = useState('');
  const [cMobile, setCMobile] = useState('');
  const [cGeminiKey, setCGeminiKey] = useState('');
  const [cPassword, setCPassword] = useState(generateTempPassword(6));
  const [cObscure, setCObscure] = useState(false);

  const [editUser, setEditUser] = useState<AdminUserSummary | null>(null);
  const [eName, setEName] = useState('');
  const [eMobile, setEMobile] = useState('');
  const [eGeminiKey, setEGeminiKey] = useState('');

  const [resendUser, setResendUser] = useState<AdminUserSummary | null>(null);
  const [rPassword, setRPassword] = useState(generateTempPassword(6));
  const [rObscure, setRObscure] = useState(false);

  const load = async (targetPage = page) => {
    setLoading(true);
    try {
      const res = await fetchUsers({
        search,
        status: statusFilter,
        datePreset,
        customFrom,
        customTo,
        page: targetPage,
      });
      setUsers(res.users);
      setTotal(res.total);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to load users.', true);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load(page);
  }, [page, statusFilter, datePreset, customFrom, customTo]);

  const handleSearchSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    setPage(1);
    load(1);
  };

  const sanitizeMobileDigits = (value: string) =>
    value.replace(/\D/g, '').slice(0, 10);

  const handleCreateSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const cleanMobile = cMobile.trim();
    if (!cName.trim() || !cEmail.trim() || cPassword.length < 6) {
      showToast('Name, email, and password (min 6 chars) are required.', true);
      return;
    }
    if (cleanMobile.length > 0 && !/^\d{10}$/.test(cleanMobile)) {
      showToast('Mobile number must be exactly 10 digits (numbers only).', true);
      return;
    }
    setMutating(true);
    try {
      const res = await createUser({
        name: cName,
        email: cEmail,
        mobile: cMobile,
        password: cPassword,
        geminiApiKey: cGeminiKey,
      });
      setCreateOpen(false);
      const sentEmail = cEmail.trim();
      setCName('');
      setCEmail('');
      setCMobile('');
      setCGeminiKey('');
      setCPassword(generateTempPassword(6));
      if (res.emailSent) {
        showToast(`User created & login credentials emailed to ${sentEmail}.`);
      } else {
        showToast(
          `User created, but email failed (${res.emailError ?? 'SMTP error'}). Share password manually.`,
          true,
        );
      }
      await load(1);
      setPage(1);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to create user.', true);
    } finally {
      setMutating(false);
    }
  };

  const handleEditSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!editUser || !eName.trim()) return;
    const cleanMobile = eMobile.trim();
    if (cleanMobile.length > 0 && !/^\d{10}$/.test(cleanMobile)) {
      showToast('Mobile number must be exactly 10 digits (numbers only).', true);
      return;
    }
    setMutating(true);
    try {
      await updateUser({
        userId: editUser.id,
        name: eName.trim(),
        mobile: eMobile.trim(),
        geminiApiKey: eGeminiKey.trim(),
      });
      setEditUser(null);
      showToast('User profile updated.');
      await load(page);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to update user.', true);
    } finally {
      setMutating(false);
    }
  };

  const handleToggle = async (u: AdminUserSummary) => {
    setMutating(true);
    try {
      await toggleUserStatus(u.id, !u.isActive);
      showToast(!u.isActive ? 'User activated.' : 'User deactivated.');
      await load(page);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to change status.', true);
    } finally {
      setMutating(false);
    }
  };

  const handleResendSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const cleanPassword = rPassword.trim();
    if (!resendUser || cleanPassword.length < 6) return;
    setMutating(true);
    try {
      const result = await resendUserCredentials(resendUser.id, cleanPassword);
      if (result.emailSent) {
        showToast(`Login ID & new temporary password sent to ${resendUser.email}.`);
      } else {
        showToast(
          `Password updated to "${cleanPassword}", but email failed to send: ${result.emailError ?? 'SMTP not configured'}.`,
          true,
        );
      }
      setResendUser(null);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to send login email.', true);
    } finally {
      setMutating(false);
    }
  };

  const totalPages = Math.max(1, Math.ceil(total / 20));

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 12 }}>
        <h1 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>User Management ({total})</h1>
        <div style={{ display: 'flex', gap: 10 }}>
          <button className="btn btn-outline" onClick={() => load(page)} disabled={loading}>
            <RefreshCw size={16} /> Refresh
          </button>
          <button
            className="btn btn-primary"
            onClick={() => {
              setCPassword(generateTempPassword(6));
              setCreateOpen(true);
            }}
          >
            <UserPlus size={16} /> Create User
          </button>
        </div>
      </div>

      {/* Filters Bar */}
      <div className="card" style={{ padding: 14, display: 'flex', flexWrap: 'wrap', gap: 12, alignItems: 'center' }}>
        <form onSubmit={handleSearchSubmit} style={{ flex: '1 1 260px', position: 'relative' }}>
          <Search
            size={16}
            color="var(--text-muted)"
            style={{ position: 'absolute', left: 12, top: '50%', transform: 'translateY(-50%)' }}
          />
          <input
            className="input"
            style={{ paddingLeft: 36 }}
            placeholder="Search by name, email, or mobile..."
            value={search}
            onChange={(e) => {
              setSearch(e.target.value);
              if (e.target.value === '') {
                setPage(1);
                fetchUsers({
                  search: '',
                  status: statusFilter,
                  datePreset,
                  customFrom,
                  customTo,
                  page: 1,
                }).then((r) => {
                  setUsers(r.users);
                  setTotal(r.total);
                });
              }
            }}
          />
        </form>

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
          <option value="active">Active</option>
          <option value="inactive">Inactive</option>
        </select>

        <select
          className="input"
          style={{ width: 170 }}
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

      {/* Users List */}
      <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
        {loading ? (
          <div className="card" style={{ padding: 32, textAlign: 'center', color: 'var(--text-secondary)' }}>
            Loading users...
          </div>
        ) : users.length === 0 ? (
          <div className="card" style={{ padding: 32, textAlign: 'center', color: 'var(--text-secondary)' }}>
            No users found matching your filters.
          </div>
        ) : (
          users.map((u) => (
            <div key={u.id} className="card" style={{ padding: 16 }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', gap: 12, flexWrap: 'wrap' }}>
                <div
                  style={{ display: 'flex', gap: 14, alignItems: 'center', cursor: 'pointer', flex: 1, minWidth: 220 }}
                  onClick={() => navigate(`/users/${u.id}`)}
                >
                  <div
                    style={{
                      width: 44,
                      height: 44,
                      borderRadius: '50%',
                      background: 'var(--surface-variant)',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      fontWeight: 800,
                      color: 'var(--primary)',
                      flexShrink: 0,
                      overflow: 'hidden',
                    }}
                  >
                    {u.avatarUrl ? (
                      <img
                        src={u.avatarUrl}
                        alt={u.name || 'User'}
                        style={{ width: '100%', height: '100%', objectFit: 'cover' }}
                        onError={(e) => {
                          (e.currentTarget as HTMLImageElement).style.display = 'none';
                        }}
                      />
                    ) : (
                      (u.name || u.email || 'U').charAt(0).toUpperCase()
                    )}
                  </div>
                  <div>
                    <div style={{ display: 'flex', alignItems: 'center', gap: 8, flexWrap: 'wrap' }}>
                      <span style={{ fontWeight: 700, fontSize: 16 }}>{u.name || 'User'}</span>
                      <span className={`badge ${u.role === 'admin' ? 'badge-blue' : 'badge-neutral'}`}>
                        {u.role === 'admin' ? 'Admin' : 'User'}
                      </span>
                      <span className={`badge ${u.isActive ? 'badge-success' : 'badge-error'}`}>
                        {u.isActive ? 'Active' : 'Inactive'}
                      </span>
                      <span className={`badge ${u.geminiApiKey ? 'badge-blue' : 'badge-neutral'}`}>
                        {u.geminiApiKey ? 'Gemini Key ✓' : 'No Gemini Key'}
                      </span>
                    </div>
                    <div style={{ fontSize: 13, color: 'var(--text-secondary)', marginTop: 2 }}>{u.email}</div>
                    {u.mobile && <div style={{ fontSize: 12.5, color: 'var(--text-muted)' }}>{u.mobile}</div>}
                  </div>
                </div>

                <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                  <button className="btn btn-outline" style={{ padding: '7px 12px', fontSize: 12.5 }} onClick={() => navigate(`/users/${u.id}`)}>
                    View Cards
                  </button>
                  <button
                    className="btn btn-outline"
                    style={{ padding: '7px 12px', fontSize: 12.5 }}
                    onClick={() => {
                      setEditUser(u);
                      setEName(u.name);
                      setEMobile(u.mobile);
                      setEGeminiKey(u.geminiApiKey);
                    }}
                  >
                    <Pencil size={14} /> Edit
                  </button>
                  <button
                    className="btn btn-outline"
                    style={{ padding: '7px 12px', fontSize: 12.5 }}
                    onClick={() => {
                      setResendUser(u);
                      setRPassword(generateTempPassword(6));
                    }}
                  >
                    <Mail size={14} /> Resend Email
                  </button>
                  <button
                    className="btn btn-outline"
                    style={{
                      padding: '7px 12px',
                      fontSize: 12.5,
                      color: u.isActive ? 'var(--error)' : '#059669',
                    }}
                    disabled={mutating}
                    onClick={() => handleToggle(u)}
                  >
                    {u.isActive ? <UserX size={14} /> : <UserCheck size={14} />}
                    {u.isActive ? 'Deactivate' : 'Activate'}
                  </button>
                </div>
              </div>

              <div
                style={{
                  marginTop: 12,
                  paddingTop: 10,
                  borderTop: '1px solid var(--border-light)',
                  display: 'flex',
                  flexWrap: 'wrap',
                  gap: 18,
                  fontSize: 12.5,
                  color: 'var(--text-secondary)',
                }}
              >
                <span><strong>{u.totalCards}</strong> Cards</span>
                <span><strong>{u.totalContacts}</strong> Contacts</span>
                <span>Joined {formatDateShort(u.createdAt)}</span>
                <span>Active {formatDateTime(u.lastActiveAt)}</span>
              </div>
            </div>
          ))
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

      {/* Create User Modal */}
      {createOpen && (
        <div className="modal-backdrop" onClick={() => !mutating && setCreateOpen(false)}>
          <div className="modal-panel" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ margin: '0 0 14px', fontSize: 18 }}>Create New User</h3>
            <form onSubmit={handleCreateSubmit} style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
              <input className="input" placeholder="Full Name *" value={cName} onChange={(e) => setCName(e.target.value)} required />
              <input className="input" type="email" placeholder="Email Address *" value={cEmail} onChange={(e) => setCEmail(e.target.value)} required />
              <input
                className="input"
                type="tel"
                inputMode="numeric"
                maxLength={10}
                pattern="[0-9]{10}"
                title="Enter a valid 10-digit mobile number"
                placeholder="Mobile Number (10 digits)"
                value={cMobile}
                onChange={(e) => setCMobile(sanitizeMobileDigits(e.target.value))}
              />
              <input className="input" placeholder="Gemini API Key (AIza...)" value={cGeminiKey} onChange={(e) => setCGeminiKey(e.target.value)} />
              <div style={{ position: 'relative' }}>
                <input
                  className="input"
                  style={{ paddingRight: 72 }}
                  type={cObscure ? 'password' : 'text'}
                  placeholder="Temporary Password (6 chars) *"
                  value={cPassword}
                  onChange={(e) => setCPassword(e.target.value)}
                  minLength={6}
                  required
                />
                <div style={{ position: 'absolute', right: 8, top: '50%', transform: 'translateY(-50%)', display: 'flex', gap: 4 }}>
                  <button
                    type="button"
                    title="Generate 6-char password"
                    onClick={() => setCPassword(generateTempPassword(6))}
                    style={{ background: 'none', border: 'none', color: 'var(--text-secondary)', padding: 4 }}
                  >
                    <RefreshCw size={16} />
                  </button>
                  <button
                    type="button"
                    onClick={() => setCObscure((o) => !o)}
                    style={{ background: 'none', border: 'none', color: 'var(--text-secondary)', padding: 4 }}
                  >
                    {cObscure ? <EyeOff size={16} /> : <Eye size={16} />}
                  </button>
                </div>
              </div>
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10, marginTop: 6 }}>
                <button type="button" className="btn btn-outline" onClick={() => setCreateOpen(false)} disabled={mutating}>
                  Cancel
                </button>
                <button type="submit" className="btn btn-primary" disabled={mutating}>
                  {mutating ? 'Creating...' : 'Create User'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Edit User Modal */}
      {editUser && (
        <div className="modal-backdrop" onClick={() => !mutating && setEditUser(null)}>
          <div className="modal-panel" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ margin: '0 0 14px', fontSize: 18 }}>Edit User Profile</h3>
            <form onSubmit={handleEditSubmit} style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
              <input className="input" placeholder="Full Name *" value={eName} onChange={(e) => setEName(e.target.value)} required />
              <input
                className="input"
                type="tel"
                inputMode="numeric"
                maxLength={10}
                pattern="[0-9]{10}"
                title="Enter a valid 10-digit mobile number"
                placeholder="Mobile Number (10 digits)"
                value={eMobile}
                onChange={(e) => setEMobile(sanitizeMobileDigits(e.target.value))}
              />
              <div>
                <label style={{ display: 'block', fontSize: 12.5, fontWeight: 600, marginBottom: 5, color: 'var(--text-secondary)' }}>
                  Gemini API Key
                </label>
                <input
                  className="input"
                  placeholder="Enter user's Gemini API Key (AIza...)"
                  value={eGeminiKey}
                  onChange={(e) => setEGeminiKey(e.target.value)}
                />
              </div>
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10, marginTop: 6 }}>
                <button type="button" className="btn btn-outline" onClick={() => setEditUser(null)} disabled={mutating}>
                  Cancel
                </button>
                <button type="submit" className="btn btn-primary" disabled={mutating}>
                  {mutating ? 'Saving...' : 'Save Changes'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Resend Login Email Modal */}
      {resendUser && (
        <div className="modal-backdrop" onClick={() => !mutating && setResendUser(null)}>
          <div className="modal-panel" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ margin: '0 0 8px', fontSize: 18 }}>Resend Login Email</h3>
            <p style={{ margin: '0 0 14px', fontSize: 13, color: 'var(--text-secondary)' }}>
              Send a new temporary password to <strong>{resendUser.email}</strong>:
            </p>
            <form onSubmit={handleResendSubmit} style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
              <div style={{ position: 'relative' }}>
                <input
                  className="input"
                  style={{ paddingRight: 72 }}
                  type={rObscure ? 'password' : 'text'}
                  placeholder="New Temporary Password (6 chars) *"
                  value={rPassword}
                  onChange={(e) => setRPassword(e.target.value)}
                  minLength={6}
                  required
                />
                <div style={{ position: 'absolute', right: 8, top: '50%', transform: 'translateY(-50%)', display: 'flex', gap: 4 }}>
                  <button
                    type="button"
                    title="Generate 6-char password"
                    onClick={() => setRPassword(generateTempPassword(6))}
                    style={{ background: 'none', border: 'none', color: 'var(--text-secondary)', padding: 4 }}
                  >
                    <RefreshCw size={16} />
                  </button>
                  <button
                    type="button"
                    onClick={() => setRObscure((o) => !o)}
                    style={{ background: 'none', border: 'none', color: 'var(--text-secondary)', padding: 4 }}
                  >
                    {rObscure ? <EyeOff size={16} /> : <Eye size={16} />}
                  </button>
                </div>
              </div>
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10, marginTop: 6 }}>
                <button type="button" className="btn btn-outline" onClick={() => setResendUser(null)} disabled={mutating}>
                  Cancel
                </button>
                <button type="submit" className="btn btn-primary" disabled={mutating}>
                  {mutating ? 'Sending...' : 'Send Email'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};
