import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { Eye, EyeOff, Lock, Mail } from 'lucide-react';
import { useAuth } from '../../../app/AuthContext';
import { useToast } from '../../../app/ToastContext';
import { forgotPassword, signInAdmin } from '../services/authApi';

export const LoginPage: React.FC = () => {
  const navigate = useNavigate();
  const { refreshSession } = useAuth();
  const { showToast } = useToast();

  const [identifier, setIdentifier] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [loading, setLoading] = useState(false);

  const [forgotOpen, setForgotOpen] = useState(false);
  const [forgotEmail, setForgotEmail] = useState('');
  const [forgotLoading, setForgotLoading] = useState(false);

  const handleLogin = async (e: React.FormEvent) => {
    e.preventDefault();
    const raw = identifier.trim().toLowerCase();
    if (!raw || password.length < 6) {
      showToast('Enter your Email / Login ID and password (min 6 chars).', true);
      return;
    }

    setLoading(true);
    try {
      await signInAdmin(raw, password);
      await refreshSession();
      showToast('Signed in to ScanX Admin Panel!');
      navigate('/dashboard', { replace: true });
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Login failed.', true);
    } finally {
      setLoading(false);
    }
  };

  const handleForgotSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!forgotEmail.trim()) {
      showToast('Please enter your Email or Login ID.', true);
      return;
    }
    setForgotLoading(true);
    try {
      await forgotPassword(forgotEmail);
      showToast('New temporary password sent to your email!');
      setIdentifier(forgotEmail.trim());
      setPassword('');
      setForgotOpen(false);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Failed to send password.', true);
    } finally {
      setForgotLoading(false);
    }
  };

  return (
    <div
      style={{
        minHeight: '100vh',
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        padding: 24,
        background: 'var(--background)',
      }}
    >
      <div className="card" style={{ width: '100%', maxWidth: 420, padding: 32 }}>
        <div style={{ textAlign: 'center', marginBottom: 24 }}>
          <img
            src="/hero_logo.png"
            alt="ScanX"
            style={{ width: 210, height: 86, objectFit: 'contain', margin: '0 auto' }}
          />
          <div style={{ fontSize: 13, color: 'var(--text-secondary)', marginTop: 6, fontWeight: 600 }}>
            Admin Web Portal
          </div>
        </div>

        <form onSubmit={handleLogin} style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
          <div>
            <label style={{ display: 'block', fontSize: 13, fontWeight: 600, marginBottom: 6 }}>
              Email or Login ID <span style={{ color: 'var(--error)' }}>*</span>
            </label>
            <div style={{ position: 'relative' }}>
              <Mail
                size={17}
                color="var(--text-muted)"
                style={{ position: 'absolute', left: 12, top: '50%', transform: 'translateY(-50%)' }}
              />
              <input
                className="input"
                style={{ paddingLeft: 38 }}
                type="text"
                placeholder="Enter your email or login ID"
                value={identifier}
                onChange={(e) => setIdentifier(e.target.value)}
                required
              />
            </div>
          </div>

          <div>
            <label style={{ display: 'block', fontSize: 13, fontWeight: 600, marginBottom: 6 }}>
              Password <span style={{ color: 'var(--error)' }}>*</span>
            </label>
            <div style={{ position: 'relative' }}>
              <Lock
                size={17}
                color="var(--text-muted)"
                style={{ position: 'absolute', left: 12, top: '50%', transform: 'translateY(-50%)' }}
              />
              <input
                className="input"
                style={{ paddingLeft: 38, paddingRight: 40 }}
                type={showPassword ? 'text' : 'password'}
                placeholder="••••••••"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                required
              />
              <button
                type="button"
                onClick={() => setShowPassword((s) => !s)}
                style={{
                  position: 'absolute',
                  right: 10,
                  top: '50%',
                  transform: 'translateY(-50%)',
                  background: 'transparent',
                  border: 'none',
                  color: 'var(--text-secondary)',
                  padding: 4,
                }}
              >
                {showPassword ? <EyeOff size={18} /> : <Eye size={18} />}
              </button>
            </div>
            <div style={{ display: 'flex', justifyContent: 'flex-end', marginTop: 6 }}>
              <button
                type="button"
                onClick={() => {
                  setForgotEmail(identifier.trim());
                  setForgotOpen(true);
                }}
                style={{
                  background: 'none',
                  border: 'none',
                  color: 'var(--brand-blue)',
                  fontSize: 13,
                  fontWeight: 600,
                  padding: 0,
                }}
              >
                Forgot Password?
              </button>
            </div>
          </div>

          <button className="btn btn-primary" type="submit" disabled={loading} style={{ width: '100%', padding: '12px' }}>
            {loading ? 'Signing In...' : 'Sign In to Admin Panel'}
          </button>
        </form>
      </div>

      {forgotOpen && (
        <div className="modal-backdrop" onClick={() => !forgotLoading && setForgotOpen(false)}>
          <div className="modal-panel" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ margin: '0 0 8px', fontSize: 18 }}>Forgot Password</h3>
            <p style={{ margin: '0 0 16px', fontSize: 13, color: 'var(--text-secondary)', lineHeight: 1.5 }}>
              Enter your registered Email or Login ID. A new temporary password will be sent directly to your email.
            </p>
            <form onSubmit={handleForgotSubmit} style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
              <input
                className="input"
                type="text"
                placeholder="Email or Login ID"
                value={forgotEmail}
                onChange={(e) => setForgotEmail(e.target.value)}
                required
              />
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10 }}>
                <button
                  type="button"
                  className="btn btn-outline"
                  onClick={() => setForgotOpen(false)}
                  disabled={forgotLoading}
                >
                  Cancel
                </button>
                <button type="submit" className="btn btn-primary" disabled={forgotLoading}>
                  {forgotLoading ? 'Sending...' : 'Send New Password'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};
