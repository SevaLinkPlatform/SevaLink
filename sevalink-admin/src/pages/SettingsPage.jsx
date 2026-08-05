import { useState } from 'react';
import { PageHeader } from '../components/PageHeader';
import { ToggleSwitch } from '../components/ToggleSwitch';
import { useToast } from '../components/ToastProvider';
import { updateProfile } from '../lib/api';

export function SettingsPage({ adminUser, onProfileUpdated }) {
  const toast = useToast();
  const [fullName, setFullName] = useState(adminUser?.fullName || '');
  const [phoneNumber, setPhoneNumber] = useState(adminUser?.phoneNumber || '');
  const [currentPassword, setCurrentPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [savingProfile, setSavingProfile] = useState(false);

  const [complaintAlerts, setComplaintAlerts] = useState(
    Boolean(adminUser?.complaintAlerts ?? true)
  );
  const [workerAlerts, setWorkerAlerts] = useState(
    Boolean(adminUser?.workerRegistrationAlerts ?? true)
  );
  const [maintenanceMode, setMaintenanceMode] = useState(
    () => localStorage.getItem('sevalink.maintenanceMode') === 'true'
  );

  async function handleProfileSubmit(e) {
    e.preventDefault();
    setSavingProfile(true);
    try {
      const payload = { fullName: fullName.trim(), phoneNumber: phoneNumber.trim() };
      if (newPassword) {
        payload.currentPassword = currentPassword;
        payload.newPassword = newPassword;
      }
      await updateProfile(payload);
      toast.success('Profile updated');
      setCurrentPassword('');
      setNewPassword('');
      await onProfileUpdated?.();
    } catch (err) {
      toast.error(err.message || 'Could not update profile');
    } finally {
      setSavingProfile(false);
    }
  }

  async function handleAlertToggle(field, value) {
    if (field === 'complaintAlerts') setComplaintAlerts(value);
    if (field === 'workerRegistrationAlerts') setWorkerAlerts(value);
    try {
      await updateProfile({ [field]: value });
      toast.success('Notification preference saved');
    } catch (err) {
      toast.error(err.message || 'Failed to save preference');
    }
  }

  function handleMaintenanceToggle(val) {
    setMaintenanceMode(val);
    localStorage.setItem('sevalink.maintenanceMode', String(val));
    toast.info(val ? 'Local maintenance flag enabled' : 'Local maintenance flag disabled');
  }

  return (
    <div className="space-y-6 animate-seva-enter max-w-3xl">
      <PageHeader
        title="Settings"
        subtitle="Manage your administrator profile and alert preferences."
      />

      <section className="bg-stone-surface border border-stone-hairline rounded-[14px] p-6">
        <h2 className="text-[15px] font-medium text-ink-primary">
          Administrator profile
        </h2>
        <p className="text-[13px] text-ink-muted mt-0.5">
          Update display name, contact number, or account password.
        </p>

        <form onSubmit={handleProfileSubmit} className="mt-5 space-y-4">
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div>
              <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
                Full name
              </label>
              <input
                type="text"
                value={fullName}
                onChange={(e) => setFullName(e.target.value)}
                className="w-full h-10 px-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] text-ink-primary focus:outline-none focus:border-accent"
              />
            </div>
            <div>
              <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
                Phone number
              </label>
              <input
                type="text"
                value={phoneNumber}
                onChange={(e) => setPhoneNumber(e.target.value)}
                className="w-full h-10 px-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] font-mono text-ink-primary focus:outline-none focus:border-accent"
              />
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 pt-2 border-t border-stone-hairline">
            <div>
              <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
                Current password
              </label>
              <input
                type="password"
                value={currentPassword}
                onChange={(e) => setCurrentPassword(e.target.value)}
                placeholder="Optional"
                className="w-full h-10 px-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] text-ink-primary focus:outline-none focus:border-accent"
              />
            </div>
            <div>
              <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
                New password
              </label>
              <input
                type="password"
                value={newPassword}
                onChange={(e) => setNewPassword(e.target.value)}
                placeholder="Leave blank to keep current"
                className="w-full h-10 px-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] text-ink-primary focus:outline-none focus:border-accent"
              />
            </div>
          </div>

          <div className="pt-2">
            <button
              type="submit"
              disabled={savingProfile}
              className="h-10 px-5 rounded-[10px] bg-accent hover:bg-accent-hover text-white text-[13px] font-medium transition-colors duration-150 seva-press disabled:opacity-60"
            >
              {savingProfile ? 'Saving...' : 'Save profile'}
            </button>
          </div>
        </form>
      </section>

      <section className="bg-stone-surface border border-stone-hairline rounded-[14px] p-6">
        <h2 className="text-[15px] font-medium text-ink-primary">
          Notifications and controls
        </h2>
        <div className="mt-3">
          <ToggleSwitch
            label="Worker registration alerts"
            description="Receive an email when a new tradesperson registers for KYC review."
            checked={workerAlerts}
            onChange={(v) => handleAlertToggle('workerRegistrationAlerts', v)}
          />
          <ToggleSwitch
            label="Dispute alerts"
            description="Receive an email when a client or worker files a complaint."
            checked={complaintAlerts}
            onChange={(v) => handleAlertToggle('complaintAlerts', v)}
          />
          <ToggleSwitch
            label="Local maintenance banner"
            description="Browser-local indicator for testing maintenance state."
            checked={maintenanceMode}
            onChange={handleMaintenanceToggle}
          />
        </div>
      </section>
    </div>
  );
}
