import React, { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { AppSelect } from '../../../shared/components/AppSelect';
import { ErpActionMenu, ErpPagination } from '../../../shared/components/ErpTableControls';
import { SkeletonTableRows } from '../../../shared/components/SkeletonLoader';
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

const PAGE_SIZE = 10;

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
        pageSize: PAGE_SIZE,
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

  const startIndex = (page - 1) * PAGE_SIZE;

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

        <AppSelect
          style={{ width: 155 }}
          value={statusFilter}
          onChange={(val) => {
            setStatusFilter(val);
            setPage(1);
          }}
          options={[
            { value: 'all', label: 'All Status' },
            { value: 'active', label: 'Active' },
            { value: 'inactive', label: 'Inactive' },
          ]}
        />

        <AppSelect
          style={{ width: 175 }}
          value={datePreset}
          onChange={(val) => {
            setDatePreset(val as AdminDateRangePreset);
            setPage(1);
          }}
          options={[
            { value: 'all', label: 'All Time' },
            { value: 'today', label: 'Today' },
            { value: 'yesterday', label: 'Yesterday' },
            { value: 'last7Days', label: 'Last 7 Days' },
            { value: 'last30Days', label: 'Last 30 Days' },
            { value: 'custom', label: 'Custom Range' },
          ]}
        />

        {datePreset === 'custom' && (
          <div style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
            <input type="date" className="input" value={customFrom} onChange={(e) => setCustomFrom(e.target.value)} />
            <span style={{ fontSize: 12, color: 'var(--text-secondary)' }}>to</span>
            <input type="date" className="input" value={customTo} onChange={(e) => setCustomTo(e.target.value)} />
          </div>
        )}
      </div>

      {/* Users ERP Table */}
      <div className="card" style={{ overflowX: 'auto' }}>
        <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: 13 }}>
          <thead>
            <tr
              style={{
                borderBottom: '1px solid var(--border)',
                background: '#F8FAFC',
                textAlign: 'left',
                color: 'var(--text-secondary)',
                fontSize: 12,
                textTransform: 'uppercase',
                letterSpacing: '0.03em',
              }}
            >
              <th style={{ padding: '12px 14px', width: 44 }}>#</th>
              <th style={{ padding: '12px 14px' }}>User</th>
              <th style={{ padding: '12px 14px' }}>Plan &amp; Key</th>
              <th style={{ padding: '12px 14px' }}>Activity</th>
              <th style={{ padding: '12px 14px' }}>Joined</th>
              <th style={{ padding: '12px 14px', textAlign: 'right', width: 72 }}>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <SkeletonTableRows rows={6} cols={6} />
            ) : users.length === 0 ? (
              <tr>
                <td colSpan={6} style={{ padding: 36, textAlign: 'center', color: 'var(--text-secondary)' }}>
                  No users found matching your filters.
                </td>
              </tr>
            ) : (
              users.map((u, idx) => (
                <tr key={u.id} style={{ borderBottom: '1px solid var(--border-light)' }}>
                  <td style={{ padding: '12px 14px', color: 'var(--text-muted)', fontWeight: 600 }}>
                    {startIndex + idx + 1}
                  </td>
                  <td
                    style={{ padding: '12px 14px', cursor: 'pointer', minWidth: 230 }}
                    onClick={() => navigate(`/users/${u.id}`)}
                  >
                    <div style={{ display: 'flex', gap: 12, alignItems: 'center' }}>
                      <div
                        style={{
                          width: 40,
                          height: 40,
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
                      <div style={{ minWidth: 0 }}>
                        <div style={{ fontWeight: 700, fontSize: 13.5, color: 'var(--text-primary)' }}>
                          {u.name || 'User'}
                        </div>
                        <div style={{ fontSize: 12, color: 'var(--text-secondary)' }}>{u.email}</div>
                        {u.mobile && (
                          <div style={{ fontSize: 11.5, color: 'var(--text-muted)' }}>{u.mobile}</div>
                        )}
                      </div>
                    </div>
                  </td>
                  <td style={{ padding: '12px 14px' }}>
                    <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
                      <span
                        className={`badge ${
                          u.planStatus === 'active' && u.planName.toLowerCase() !== 'free'
                            ? 'badge-success'
                            : 'badge-neutral'
                        }`}
                      >
                        Plan: {u.planName || 'Free'}
                      </span>
                      <span className={`badge ${u.geminiApiKey ? 'badge-blue' : 'badge-neutral'}`}>
                        {u.geminiApiKey ? 'Gemini Key ✓' : 'No Gemini Key'}
                      </span>
                    </div>
                  </td>
                  <td style={{ padding: '12px 14px', whiteSpace: 'nowrap', color: 'var(--text-secondary)' }}>
                    <div>
                      <strong>{u.totalCards}</strong> Cards · <strong>{u.totalContacts}</strong> Contacts
                    </div>
                    <div style={{ fontSize: 11.5, color: 'var(--text-muted)', marginTop: 2 }}>
                      Active {formatDateTime(u.lastActiveAt)}
                    </div>
                  </td>
                  <td style={{ padding: '12px 14px', whiteSpace: 'nowrap', color: 'var(--text-secondary)' }}>
                    {formatDateShort(u.createdAt)}
                  </td>
                  <td style={{ padding: '12px 14px', textAlign: 'right' }}>
                    <ErpActionMenu
                      openUpward={idx >= users.length - 2 && users.length > 2}
                      actions={[
                        {
                          label: 'View Details',
                          icon: <Eye size={14} />,
                          onClick: () => navigate(`/users/${u.id}`),
                        },
                        {
                          label: 'Edit User',
                          icon: <Pencil size={14} />,
                          onClick: () => {
                            setEditUser(u);
                            setEName(u.name);
                            setEMobile(u.mobile);
                            setEGeminiKey(u.geminiApiKey);
                          },
                        },
                        {
                          label: 'Resend Email',
                          icon: <Mail size={14} />,
                          onClick: () => {
                            setResendUser(u);
                            setRPassword(generateTempPassword(6));
                          },
                        },
                        {
                          label: u.isActive ? 'Deactivate User' : 'Activate User',
                          icon: u.isActive ? <UserX size={14} /> : <UserCheck size={14} />,
                          danger: u.isActive,
                          disabled: mutating,
                          onClick: () => handleToggle(u),
                        },
                      ]}
                    />
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>

        <ErpPagination
          totalItems={total}
          pageSize={PAGE_SIZE}
          currentPage={page}
          onPageChange={setPage}
          itemLabel="users"
        />
      </div>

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
