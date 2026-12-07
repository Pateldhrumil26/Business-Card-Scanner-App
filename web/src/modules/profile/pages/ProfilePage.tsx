import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { KeyRound, LogOut } from 'lucide-react';
import { useAuth } from '../../../app/AuthContext';
import { useToast } from '../../../app/ToastContext';
import { supabase } from '../../../shared/lib/supabase';

export const ProfilePage: React.FC = () => {
  const navigate = useNavigate();
  const { admin, logout } = useAuth();
  const { showToast } = useToast();

  const [pwOpen, setPwOpen] = useState(false);
  const [currentPassword, setCurrentPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [saving, setSaving] = useState(false);

  const name = admin?.name ?? 'Admin';
  const email = admin?.email ?? '';
  const mobile = admin?.mobile ?? '';

  const initials = (name || email || 'AD')
    .split(' ')
    .map((p) => p[0])
    .join('')
    .slice(0, 2)
    .toUpperCase();

  const handleLogout = async () => {
    await logout();
    showToast('Logged out successfully.');
    navigate('/login', { replace: true });
  };

  const handleChangePassword = async (e: React.FormEvent) => {
    e.preventDefault();
    if (newPassword.length < 6) {
      showToast('New password must be at least 6 characters.', true);
      return;
    }
    if (newPassword !== confirmPassword) {
      showToast('Passwords do not match.', true);
      return;
    }
    setSaving(true);
    try {
      const { error: signInErr } = await supabase.auth.signInWithPassword({
        email,
        password: currentPassword,
      });
      if (signInErr) throw new Error('Current password is incorrect.');

      const { error: updErr } = await supabase.auth.updateUser({
        password: newPassword,
        data: { must_change_password: false },
      });
      if (updErr) throw new Error(updErr.message);

      showToast('Password changed successfully!');
      setPwOpen(false);
      setCurrentPassword('');
      setNewPassword('');
      setConfirmPassword('');
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to change password.', true);
    } finally {
      setSaving(false);
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18, maxWidth: 680 }}>
      <h1 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>Admin Profile & Settings</h1>

      <div className="card" style={{ padding: 28, textAlign: 'center' }}>
        <div
          style={{
            width: 72,
            height: 72,
            borderRadius: '50%',
            background: 'var(--primary)',
            color: '#fff',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            fontSize: 24,
            fontWeight: 800,
            margin: '0 auto 14px',
          }}
        >
          {initials}
        </div>
        <div style={{ fontSize: 20, fontWeight: 800 }}>{name}</div>
        <div style={{ fontSize: 14, color: 'var(--text-secondary)', marginTop: 4 }}>{email}</div>
        {mobile && <div style={{ fontSize: 13.5, color: 'var(--text-muted)', marginTop: 2 }}>{mobile}</div>}
      </div>

      <div className="card" style={{ overflow: 'hidden' }}>
        <div
          onClick={() => setPwOpen(true)}
          style={{
            padding: '16px 20px',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            cursor: 'pointer',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: 14 }}>
            <KeyRound size={20} color="var(--text-secondary)" />
            <span style={{ fontWeight: 600, fontSize: 15 }}>Change Password</span>
          </div>
          <span style={{ color: 'var(--text-muted)' }}>›</span>
        </div>
      </div>

      <button
        className="card"
        onClick={handleLogout}
        style={{
          padding: '15px 20px',
          display: 'flex',
          alignItems: 'center',
          gap: 12,
          color: 'var(--error)',
          fontWeight: 700,
          fontSize: 15,
          background: 'var(--surface)',
          textAlign: 'left',
        }}
      >
        <LogOut size={19} /> Log Out
      </button>

      {pwOpen && (
        <div className="modal-backdrop" onClick={() => !saving && setPwOpen(false)}>
          <div className="modal-panel" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ margin: '0 0 14px', fontSize: 18 }}>Change Password</h3>
            <form onSubmit={handleChangePassword} style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
              <input
                className="input"
                type="password"
                placeholder="Current Password *"
                value={currentPassword}
                onChange={(e) => setCurrentPassword(e.target.value)}
                required
              />
              <input
                className="input"
                type="password"
                placeholder="New Password (min 6 chars) *"
                value={newPassword}
                onChange={(e) => setNewPassword(e.target.value)}
                minLength={6}
                required
              />
              <input
                className="input"
                type="password"
                placeholder="Confirm New Password *"
                value={confirmPassword}
                onChange={(e) => setConfirmPassword(e.target.value)}
                minLength={6}
                required
              />
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10, marginTop: 6 }}>
                <button type="button" className="btn btn-outline" onClick={() => setPwOpen(false)} disabled={saving}>
                  Cancel
                </button>
                <button type="submit" className="btn btn-primary" disabled={saving}>
                  {saving ? 'Updating...' : 'Update Password'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};
