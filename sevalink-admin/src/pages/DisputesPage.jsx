import { useMemo, useState } from 'react';
import { Search, RefreshCw, Eye, CheckCircle2 } from 'lucide-react';
import { PageHeader } from '../components/PageHeader';
import { StatCard } from '../components/StatCard';
import { StatusBadge } from '../components/StatusBadge';
import { Modal } from '../components/Modal';
import { useToast } from '../components/ToastProvider';
import { updateComplaintStatus } from '../lib/api';

export function DisputesPage({ complaints, loading, onReload }) {
  const toast = useToast();
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [viewTarget, setViewTarget] = useState(null);
  const [actionTarget, setActionTarget] = useState(null);
  const [nextStatus, setNextStatus] = useState('Resolved');
  const [submitting, setSubmitting] = useState(false);

  const counts = useMemo(() => {
    let pending = 0;
    let resolved = 0;
    let high = 0;
    complaints.forEach((c) => {
      const s = String(c.status || '').toUpperCase();
      if (s === 'PENDING') pending++;
      else if (s === 'RESOLVED') resolved++;
      if (String(c.priority || '').toUpperCase() === 'HIGH') high++;
    });
    return { total: complaints.length, pending, resolved, high };
  }, [complaints]);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return complaints.filter((c) => {
      const s = String(c.status || '').toUpperCase();
      if (statusFilter !== 'ALL' && s !== statusFilter) return false;
      if (q) {
        const text = `${c.jobTitle || ''} ${c.description || ''} ${c.complainerName || ''} ${c.category || ''}`.toLowerCase();
        if (!text.includes(q)) return false;
      }
      return true;
    });
  }, [complaints, search, statusFilter]);

  async function handleStatusSubmit(e) {
    e.preventDefault();
    setSubmitting(true);
    try {
      await updateComplaintStatus(actionTarget.id, nextStatus);
      toast.success(`Complaint marked as ${nextStatus.toLowerCase()}`);
      setActionTarget(null);
      await onReload();
    } catch (err) {
      toast.error(err.message || 'Could not update complaint');
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <div className="space-y-6 animate-seva-enter">
      <PageHeader
        title="Disputes"
        subtitle="Review filed complaints and record resolution outcomes."
        action={
          <button
            type="button"
            onClick={onReload}
            className="h-9 px-3.5 rounded-[10px] bg-stone-surface border border-stone-hairline text-[13px] font-medium text-ink-primary hover:bg-stone-raised transition-colors duration-150 inline-flex items-center gap-2 seva-press"
          >
            <RefreshCw className="w-3.5 h-3.5 text-ink-muted" strokeWidth={1.6} />
            <span>Refresh</span>
          </button>
        }
      />

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard label="Total reports" value={counts.total} loading={loading} />
        <StatCard
          label="Open disputes"
          value={counts.pending}
          accent={counts.pending > 0}
          loading={loading}
        />
        <StatCard label="Resolved" value={counts.resolved} loading={loading} />
        <StatCard label="High priority" value={counts.high} loading={loading} />
      </div>

      <div className="bg-stone-surface border border-stone-hairline rounded-[14px] overflow-hidden">
        <div className="p-4 border-b border-stone-hairline flex flex-col md:flex-row md:items-center justify-between gap-3">
          <div className="relative flex-1 max-w-md">
            <Search
              className="w-4 h-4 text-ink-muted absolute left-3 top-1/2 -translate-y-1/2"
              strokeWidth={1.6}
            />
            <input
              type="text"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search complaints by job, party, or category"
              className="w-full h-9 pl-9 pr-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[13px] text-ink-primary placeholder:text-ink-muted focus:outline-none focus:border-accent focus:bg-stone-surface transition-colors duration-150"
            />
          </div>

          <div className="flex items-center gap-1.5 flex-wrap">
            {['ALL', 'PENDING', 'RESOLVED', 'SUSPENDED'].map((s) => (
              <button
                key={s}
                type="button"
                onClick={() => setStatusFilter(s)}
                className={`h-8 px-3 rounded-[8px] text-[13px] font-medium transition-colors duration-150 ${
                  statusFilter === s
                    ? 'bg-ink-primary text-white'
                    : 'bg-stone-bg text-ink-secondary hover:bg-stone-raised'
                }`}
              >
                {s === 'ALL' ? 'All' : s.charAt(0) + s.slice(1).toLowerCase()}
              </button>
            ))}
          </div>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full text-left border-collapse">
            <thead>
              <tr className="border-b border-stone-hairline bg-stone-bg/50 text-[12px] font-medium text-ink-muted">
                <th className="py-3 px-4">Job</th>
                <th className="py-3 px-4">Filed by</th>
                <th className="py-3 px-4">Category</th>
                <th className="py-3 px-4">Priority</th>
                <th className="py-3 px-4">Status</th>
                <th className="py-3 px-4 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-stone-hairline text-[14px]">
              {loading ? (
                <tr>
                  <td colSpan={6} className="py-10 text-center text-ink-muted">
                    Loading complaints...
                  </td>
                </tr>
              ) : filtered.length === 0 ? (
                <tr>
                  <td colSpan={6} className="py-10 text-center text-ink-muted">
                    No disputes match your current filter.
                  </td>
                </tr>
              ) : (
                filtered.map((c) => (
                  <tr
                    key={c.id}
                    className="hover:bg-stone-bg/60 transition-colors duration-150"
                  >
                    <td className="py-3 px-4 max-w-[220px]">
                      <p className="font-medium text-ink-primary truncate" title={c.jobTitle || `Job #${c.jobId}`}>{c.jobTitle || `Job #${c.jobId}`}</p>
                      <p className="text-[12px] text-ink-muted truncate" title={c.description}>
                        {c.description}
                      </p>
                    </td>
                    <td className="py-3 px-4 max-w-[160px]">
                      <p className="text-ink-primary truncate">{c.complainerName || '—'}</p>
                      <p className="text-[12px] text-ink-muted truncate">{c.complainerRole || ''}</p>
                    </td>
                    <td className="py-3 px-4 max-w-[140px] text-ink-secondary truncate">{c.category || 'General'}</td>
                    <td className="py-3 px-4">
                      <StatusBadge status={c.priority || 'MEDIUM'} />
                    </td>
                    <td className="py-3 px-4">
                      <StatusBadge status={c.status || 'PENDING'} />
                    </td>
                    <td className="py-3 px-4 text-right">
                      <div className="inline-flex items-center gap-1.5">
                        <button
                          type="button"
                          onClick={() => setViewTarget(c)}
                          className="h-8 w-8 rounded-[8px] border border-stone-hairline bg-stone-surface hover:bg-stone-raised text-ink-secondary inline-flex items-center justify-center transition-colors duration-150"
                          title="Inspect complaint"
                        >
                          <Eye className="w-3.5 h-3.5" strokeWidth={1.6} />
                        </button>
                        <button
                          type="button"
                          onClick={() => {
                            setActionTarget(c);
                            setNextStatus('Resolved');
                          }}
                          className="h-8 px-2.5 rounded-[8px] bg-accent hover:bg-accent-hover text-white text-[12px] font-medium inline-flex items-center gap-1 whitespace-nowrap shrink-0 transition-colors duration-150 seva-press"
                        >
                          <CheckCircle2 className="w-3.5 h-3.5" strokeWidth={1.6} />
                          <span>Update</span>
                        </button>
                      </div>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      <Modal
        open={!!viewTarget}
        onClose={() => setViewTarget(null)}
        title={`Dispute #${viewTarget?.id ?? ''}`}
        subtitle={viewTarget?.jobTitle}
      >
        {viewTarget && (
          <div className="space-y-4 text-[14px]">
            <div>
              <p className="text-[12px] text-ink-muted">Description</p>
              <p className="text-ink-primary mt-1 leading-relaxed break-words">{viewTarget.description}</p>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 pt-3 border-t border-stone-hairline">
              <div className="min-w-0 p-3.5 rounded-[10px] bg-stone-bg border border-stone-hairline">
                <p className="text-[12px] text-ink-muted truncate">Filed by ({viewTarget.complainerRole || 'User'})</p>
                <p className="font-medium text-ink-primary mt-1 break-words">{viewTarget.complainerName || '—'}</p>
                <p className="text-[12px] text-ink-secondary mt-0.5 break-all">{viewTarget.complainerEmail || '—'}</p>
                <p className="text-[12px] font-mono text-ink-muted mt-0.5 break-all">{viewTarget.complainerPhone || '—'}</p>
              </div>
              <div className="min-w-0 p-3.5 rounded-[10px] bg-stone-bg border border-stone-hairline">
                <p className="text-[12px] text-ink-muted truncate">Other party ({viewTarget.otherPartyRole || 'User'})</p>
                <p className="font-medium text-ink-primary mt-1 break-words">{viewTarget.otherPartyName || '—'}</p>
                <p className="text-[12px] text-ink-secondary mt-0.5 break-all">{viewTarget.otherPartyEmail || '—'}</p>
                <p className="text-[12px] font-mono text-ink-muted mt-0.5 break-all">{viewTarget.otherPartyPhone || '—'}</p>
              </div>
            </div>
          </div>
        )}
      </Modal>

      <Modal
        open={!!actionTarget}
        onClose={() => setActionTarget(null)}
        title="Update dispute status"
        subtitle={actionTarget?.jobTitle}
        footer={
          <>
            <button
              type="button"
              onClick={() => setActionTarget(null)}
              className="h-9 px-4 rounded-[10px] border border-stone-hairline bg-stone-surface text-[13px] font-medium text-ink-secondary hover:bg-stone-raised"
            >
              Cancel
            </button>
            <button
              type="submit"
              form="dispute-status-form"
              disabled={submitting}
              className="h-9 px-4 rounded-[10px] bg-accent hover:bg-accent-hover text-white text-[13px] font-medium seva-press disabled:opacity-60"
            >
              {submitting ? 'Saving...' : 'Save status'}
            </button>
          </>
        }
      >
        <form id="dispute-status-form" onSubmit={handleStatusSubmit} className="space-y-4">
          <div>
            <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
              Resolution status
            </label>
            <select
              value={nextStatus}
              onChange={(e) => setNextStatus(e.target.value)}
              className="w-full h-10 px-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] text-ink-primary focus:outline-none focus:border-accent"
            >
              <option value="Resolved">Resolved</option>
              <option value="Suspended">Suspended</option>
              <option value="Pending">Pending</option>
            </select>
          </div>
        </form>
      </Modal>
    </div>
  );
}
