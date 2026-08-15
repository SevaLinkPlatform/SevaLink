import { useState } from 'react';
import { Eye, EyeOff, ArrowLeft, KeyRound, Mail, Lock } from 'lucide-react';
import App from './App';
import { BrandMark } from './components/BrandMark';
import { useToast } from './components/ToastProvider';
import {
  login as apiLogin,
  forgotPassword as apiForgotPassword,
  resetPassword as apiResetPassword,
  clearSession,
} from './lib/api';
import loginBg from './assets/login-bg.jpg';

export default function Login() {
  const toast = useToast();
  const [isAuthenticated, setIsAuthenticated] = useState(
    () => !!localStorage.getItem('accessToken')
  );
  const [mode, setMode] = useState('login'); // 'login' | 'forgot' | 'reset'

  const [identifier, setIdentifier] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);

  const [forgotEmail, setForgotEmail] = useState('');
  const [resetPin, setResetPin] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [showNewPassword, setShowNewPassword] = useState(false);

  const [error, setError] = useState('');
  const [submitting, setSubmitting] = useState(false);

  if (isAuthenticated) {
    return (
      <App
        onLogout={() => {
          clearSession();
          setIsAuthenticated(false);
          setPassword('');
          toast.info('Signed out');
        }}
      />
    );
  }

  async function handleLogin(e) {
    e.preventDefault();
    setError('');
    if (!identifier.trim() || !password) {
      setError('Enter your email or phone and password');
      return;
    }
    setSubmitting(true);
    try {
      const user = await apiLogin(identifier.trim(), password);
      if (user?.role && user.role !== 'ADMIN') {
        clearSession();
        setError('This console is restricted to administrator accounts');
        return;
      }
      toast.success('Signed in to SevaLink Operations');
      setIsAuthenticated(true);
    } catch (err) {
      setError(err.message || 'Sign in failed');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleForgot(e) {
    e.preventDefault();
    setError('');
    if (!forgotEmail.trim()) {
      setError('Enter your administrator email address');
      return;
    }
    setSubmitting(true);
    try {
      const msg = await apiForgotPassword(forgotEmail.trim());
      toast.success(msg);
      setMode('reset');
    } catch (err) {
      setError(err.message || 'Could not send reset code');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleReset(e) {
    e.preventDefault();
    setError('');
    if (!resetPin.trim() || newPassword.length < 8) {
      setError('Enter the 6-digit code and a password of at least 8 characters');
      return;
    }
    setSubmitting(true);
    try {
      const msg = await apiResetPassword(resetPin.trim(), newPassword);
      toast.success(msg);
      setResetPin('');
      setNewPassword('');
      setMode('login');
    } catch (err) {
      setError(err.message || 'Could not reset password');
    } finally {
      setSubmitting(false);
    }
  }

  const inputClass =
    'w-full h-11 pl-10 pr-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] text-ink-primary placeholder:text-ink-muted focus:outline-none focus:border-accent focus:bg-stone-surface transition-colors duration-150';

  return (
    <div className="min-h-screen w-full relative flex items-center bg-stone-bg overflow-x-hidden">
      <img
        src={loginBg}
        alt=""
        aria-hidden="true"
        className="absolute inset-0 w-full h-full object-cover object-right select-none"
      />
      <div
        aria-hidden="true"
        className="absolute inset-0 bg-gradient-to-r from-[#F7F6F3]/95 via-[#F7F6F3]/80 to-[#F7F6F3]/15"
      />

      <main className="relative z-10 w-full max-w-6xl mx-auto px-6 py-12 flex items-center">
        <section className="w-full max-w-[400px] bg-stone-surface border border-stone-hairline rounded-[18px] p-6 sm:p-8 shadow-[0_8px_24px_rgba(0,0,0,0.06)] animate-seva-enter">
          <BrandMark subtitle="Operations desk" />

          <div className="mt-7">
            <h1 className="text-[22px] font-medium tracking-[-0.015em] text-ink-primary">
              {mode === 'login'
                ? 'Sign in'
                : mode === 'forgot'
                ? 'Reset password'
                : 'Enter reset code'}
            </h1>
            <p className="text-[14px] text-ink-secondary mt-1">
              {mode === 'login'
                ? 'Manage worker verification, jobs, and disputes across SevaLink.'
                : mode === 'forgot'
                ? 'We will email a 6-digit verification code to your admin address.'
                : 'Enter the code sent to your email and choose a new password.'}
            </p>
          </div>

          {error && (
            <div className="mt-5 px-3.5 py-2.5 rounded-[10px] bg-status-danger-bg border border-status-danger/20 text-[13px] text-status-danger">
              {error}
            </div>
          )}

          {mode === 'login' && (
            <form onSubmit={handleLogin} className="mt-6 space-y-4">
              <div>
                <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
                  Email or phone
                </label>
                <div className="relative">
                  <Mail
                    className="w-4 h-4 text-ink-muted absolute left-3.5 top-1/2 -translate-y-1/2"
                    strokeWidth={1.6}
                  />
                  <input
                    type="text"
                    value={identifier}
                    onChange={(e) => setIdentifier(e.target.value)}
                    placeholder="admin@sevalink.lk"
                    autoComplete="username"
                    className={inputClass}
                  />
                </div>
              </div>

              <div>
                <div className="flex items-center justify-between mb-1.5">
                  <label className="block text-[13px] font-medium text-ink-secondary">
                    Password
                  </label>
                  <button
                    type="button"
                    onClick={() => {
                      setError('');
                      setMode('forgot');
                    }}
                    className="text-[12px] text-ink-secondary hover:text-accent transition-colors duration-150"
                  >
                    Forgot password
                  </button>
                </div>
                <div className="relative">
                  <Lock
                    className="w-4 h-4 text-ink-muted absolute left-3.5 top-1/2 -translate-y-1/2"
                    strokeWidth={1.6}
                  />
                  <input
                    type={showPassword ? 'text' : 'password'}
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    placeholder="Enter your password"
                    autoComplete="current-password"
                    className={`${inputClass} pr-10`}
                  />
                  <button
                    type="button"
                    onClick={() => setShowPassword((s) => !s)}
                    className="absolute right-3 top-1/2 -translate-y-1/2 text-ink-muted hover:text-ink-primary transition-colors duration-150"
                    aria-label={showPassword ? 'Hide password' : 'Show password'}
                  >
                    {showPassword ? (
                      <EyeOff className="w-4 h-4" strokeWidth={1.6} />
                    ) : (
                      <Eye className="w-4 h-4" strokeWidth={1.6} />
                    )}
                  </button>
                </div>
              </div>

              <button
                type="submit"
                disabled={submitting}
                className="w-full h-11 mt-2 rounded-[10px] bg-accent hover:bg-accent-hover text-white text-[14px] font-medium transition-colors duration-150 seva-press disabled:opacity-60"
              >
                {submitting ? 'Signing in...' : 'Sign in'}
              </button>
            </form>
          )}

          {mode === 'forgot' && (
            <form onSubmit={handleForgot} className="mt-6 space-y-4">
              <div>
                <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
                  Administrator email
                </label>
                <div className="relative">
                  <Mail
                    className="w-4 h-4 text-ink-muted absolute left-3.5 top-1/2 -translate-y-1/2"
                    strokeWidth={1.6}
                  />
                  <input
                    type="email"
                    value={forgotEmail}
                    onChange={(e) => setForgotEmail(e.target.value)}
                    placeholder="admin@sevalink.lk"
                    className={inputClass}
                  />
                </div>
              </div>

              <button
                type="submit"
                disabled={submitting}
                className="w-full h-11 rounded-[10px] bg-accent hover:bg-accent-hover text-white text-[14px] font-medium transition-colors duration-150 seva-press disabled:opacity-60"
              >
                {submitting ? 'Sending code...' : 'Send reset code'}
              </button>

              <button
                type="button"
                onClick={() => {
                  setError('');
                  setMode('login');
                }}
                className="w-full h-10 rounded-[10px] flex items-center justify-center gap-2 text-[13px] text-ink-secondary hover:text-ink-primary hover:bg-stone-raised transition-colors duration-150"
              >
                <ArrowLeft className="w-4 h-4" strokeWidth={1.6} />
                <span>Back to sign in</span>
              </button>
            </form>
          )}

          {mode === 'reset' && (
            <form onSubmit={handleReset} className="mt-6 space-y-4">
              <div>
                <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
                  6-digit verification code
                </label>
                <div className="relative">
                  <KeyRound
                    className="w-4 h-4 text-ink-muted absolute left-3.5 top-1/2 -translate-y-1/2"
                    strokeWidth={1.6}
                  />
                  <input
                    type="text"
                    value={resetPin}
                    onChange={(e) => setResetPin(e.target.value)}
                    placeholder="123456"
                    className={`${inputClass} font-mono tracking-wider`}
                  />
                </div>
              </div>

              <div>
                <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
                  New password
                </label>
                <div className="relative">
                  <Lock
                    className="w-4 h-4 text-ink-muted absolute left-3.5 top-1/2 -translate-y-1/2"
                    strokeWidth={1.6}
                  />
                  <input
                    type={showNewPassword ? 'text' : 'password'}
                    value={newPassword}
                    onChange={(e) => setNewPassword(e.target.value)}
                    placeholder="At least 8 characters"
                    className={`${inputClass} pr-10`}
                  />
                  <button
                    type="button"
                    onClick={() => setShowNewPassword((s) => !s)}
                    className="absolute right-3 top-1/2 -translate-y-1/2 text-ink-muted hover:text-ink-primary transition-colors duration-150"
                    aria-label={showNewPassword ? 'Hide password' : 'Show password'}
                  >
                    {showNewPassword ? (
                      <EyeOff className="w-4 h-4" strokeWidth={1.6} />
                    ) : (
                      <Eye className="w-4 h-4" strokeWidth={1.6} />
                    )}
                  </button>
                </div>
              </div>

              <button
                type="submit"
                disabled={submitting}
                className="w-full h-11 rounded-[10px] bg-accent hover:bg-accent-hover text-white text-[14px] font-medium transition-colors duration-150 seva-press disabled:opacity-60"
              >
                {submitting ? 'Updating password...' : 'Update password'}
              </button>

              <button
                type="button"
                onClick={() => {
                  setError('');
                  setMode('login');
                }}
                className="w-full h-10 rounded-[10px] flex items-center justify-center gap-2 text-[13px] text-ink-secondary hover:text-ink-primary hover:bg-stone-raised transition-colors duration-150"
              >
                <ArrowLeft className="w-4 h-4" strokeWidth={1.6} />
                <span>Back to sign in</span>
              </button>
            </form>
          )}
        </section>
      </main>
    </div>
  );
}
