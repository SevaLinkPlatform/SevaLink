const TONE_MAP = {
  // Positive
  VERIFIED: 'bg-status-positive-bg text-status-positive',
  ACTIVE: 'bg-status-positive-bg text-status-positive',
  COMPLETED: 'bg-status-positive-bg text-status-positive',
  RESOLVED: 'bg-status-positive-bg text-status-positive',
  ACCEPTED: 'bg-status-positive-bg text-status-positive',

  // Warning
  PENDING: 'bg-status-warning-bg text-status-warning',
  ASSIGNED: 'bg-status-warning-bg text-status-warning',
  IN_PROGRESS: 'bg-status-warning-bg text-status-warning',
  MEDIUM: 'bg-status-warning-bg text-status-warning',

  // Danger
  REJECTED: 'bg-status-danger-bg text-status-danger',
  BLOCKED: 'bg-status-danger-bg text-status-danger',
  SUSPENDED: 'bg-status-danger-bg text-status-danger',
  CANCELLED: 'bg-status-danger-bg text-status-danger',
  HIGH: 'bg-status-danger-bg text-status-danger',

  // Info
  OPEN: 'bg-status-info-bg text-status-info',
  CLIENT: 'bg-status-info-bg text-status-info',
  WORKER: 'bg-accent-soft text-accent',
  ADMIN: 'bg-stone-raised text-ink-primary',
  LOW: 'bg-stone-raised text-ink-secondary',
};

function formatLabel(value) {
  if (!value) return 'Unknown';
  const str = String(value).replace(/_/g, ' ').toLowerCase();
  return str.charAt(0).toUpperCase() + str.slice(1);
}

export function StatusBadge({ status, label }) {
  const key = String(status || '').toUpperCase().replace(/\s+/g, '_');
  const tone = TONE_MAP[key] || 'bg-stone-raised text-ink-secondary';

  return (
    <span
      className={`inline-flex items-center px-2.5 py-0.5 rounded-[6px] text-[12px] font-medium leading-5 whitespace-nowrap ${tone}`}
    >
      {label ?? formatLabel(status)}
    </span>
  );
}
