import { useMemo, useState } from 'react';
import { Search, Eye, Pencil, Trash2 } from 'lucide-react';
import { PageHeader } from '../components/PageHeader';
import { StatCard } from '../components/StatCard';
import { StatusBadge } from '../components/StatusBadge';
import { Modal } from '../components/Modal';
import { useToast } from '../components/ToastProvider';
import { updateJob, deleteJob } from '../lib/api';

export function JobsPage({ jobs, loading, onReload }) {
  const toast = useToast();
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [modal, setModal] = useState({ type: null, job: null });
  const [editForm, setEditForm] = useState({ title: '', description: '', status: 'OPEN' });
  const [submitting, setSubmitting] = useState(false);

  const counts = useMemo(() => {
    let open = 0;
    let assigned = 0;
    let completed = 0;
    jobs.forEach((j) => {
      const s = String(j.status || '').toUpperCase();
      if (s === 'OPEN') open++;
      else if (s === 'ASSIGNED') assigned++;
      else if (s === 'COMPLETED') completed++;
    });
    return { total: jobs.length, open, assigned, completed };
  }, [jobs]);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return jobs.filter((j) => {
      const s = String(j.status || '').toUpperCase();
      if (statusFilter !== 'ALL' && s !== statusFilter) return false;
      if (q) {
        const title = String(j.title || '').toLowerCase();
        const loc = String(j.locationName || '').toLowerCase();
        const cat = String(j.categoryName || j.category?.name || '').toLowerCase();
        if (!title.includes(q) && !loc.includes(q) && !cat.includes(q)) return false;
      }
      return true;
    });
  }, [jobs, search, statusFilter]);

  function openEdit(job) {
    setEditForm({
      title: job.title || '',
      description: job.description || '',
      status: job.status || 'OPEN',
    });
    setModal({ type: 'edit', job });
  }

  async function handleSaveEdit(e) {
    e.preventDefault();
    setSubmitting(true);
    try {
      await updateJob(modal.job.id, editForm);
      toast.success('Job updated');
      setModal({ type: null, job: null });
      await onReload();
    } catch (err) {
      toast.error(err.message || 'Failed to update job');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleDelete() {
    setSubmitting(true);
    try {
      await deleteJob(modal.job.id);
      toast.success('Job deleted');
      setModal({ type: null, job: null });
      await onReload();
    } catch (err) {
      toast.error(err.message || 'Failed to delete job');
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <div className="space-y-6 animate-seva-enter">
      <PageHeader
        title="Jobs"
        subtitle="Monitor posted service requests, budgets, and completion status."
      />

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard label="Total jobs" value={counts.total} loading={loading} />
        <StatCard label="Open" value={counts.open} loading={loading} />
        <StatCard label="Assigned" value={counts.assigned} loading={loading} />
        <StatCard label="Completed" value={counts.completed} loading={loading} />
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
              placeholder="Search jobs by title, trade, or location"
              className="w-full h-9 pl-9 pr-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[13px] text-ink-primary placeholder:text-ink-muted focus:outline-none focus:border-accent focus:bg-stone-surface transition-colors duration-150"
            />
          </div>

          <div className="flex items-center gap-1.5 flex-wrap">
            {['ALL', 'OPEN', 'ASSIGNED', 'COMPLETED', 'CANCELLED'].map((s) => (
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
                <th className="py-3 px-4">Trade</th>
                <th className="py-3 px-4">Location</th>
                <th className="py-3 px-4 text-right">Budget</th>
                <th className="py-3 px-4">Status</th>
                <th className="py-3 px-4 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-stone-hairline text-[14px]">
              {loading ? (
                <tr>
                  <td colSpan={6} className="py-10 text-center text-ink-muted">
                    Loading jobs...
                  </td>
                </tr>
              ) : filtered.length === 0 ? (
                <tr>
                  <td colSpan={6} className="py-10 text-center text-ink-muted">
                    No jobs match your filters.
                  </td>
                </tr>
              ) : (
                filtered.map((j) => (
                  <tr
                    key={j.id}
                    className="hover:bg-stone-bg/60 transition-colors duration-150"
                  >
                    <td className="py-3 px-4 max-w-[220px]">
                      <p className="font-medium text-ink-primary truncate" title={j.title || `Job #${j.id}`}>{j.title || `Job #${j.id}`}</p>
                      <p className="text-[12px] text-ink-muted truncate">
                        {j.clientName || j.client?.fullName || 'Client'}
                      </p>
                    </td>
                    <td className="py-3 px-4 text-ink-secondary">
                      {j.categoryName || j.category?.name || 'General'}
                    </td>
                    <td className="py-3 px-4 text-ink-secondary max-w-[200px] truncate">
                      {j.locationName || '—'}
                    </td>
                    <td className="py-3 px-4 text-right font-mono text-[13px] tabular-nums text-ink-primary">
                      Rs. {Number(j.budgetMax || j.budgetMin || 0).toLocaleString()}
                    </td>
                    <td className="py-3 px-4">
                      <StatusBadge status={j.status} />
                    </td>
                    <td className="py-3 px-4 text-right">
                      <div className="inline-flex items-center gap-1.5">
                        <button
                          type="button"
                          onClick={() => setModal({ type: 'view', job: j })}
                          className="h-8 w-8 rounded-[8px] border border-stone-hairline bg-stone-surface hover:bg-stone-raised text-ink-secondary inline-flex items-center justify-center transition-colors duration-150"
                          title="View job"
                        >
                          <Eye className="w-3.5 h-3.5" strokeWidth={1.6} />
                        </button>
                        <button
                          type="button"
                          onClick={() => openEdit(j)}
                          className="h-8 w-8 rounded-[8px] border border-stone-hairline bg-stone-surface hover:bg-stone-raised text-ink-secondary inline-flex items-center justify-center transition-colors duration-150"
                          title="Edit job"
                        >
                          <Pencil className="w-3.5 h-3.5" strokeWidth={1.6} />
                        </button>
                        <button
                          type="button"
                          onClick={() => setModal({ type: 'delete', job: j })}
                          className="h-8 w-8 rounded-[8px] border border-stone-hairline bg-stone-surface hover:bg-status-danger-bg hover:text-status-danger text-ink-secondary inline-flex items-center justify-center transition-colors duration-150"
                          title="Delete job"
                        >
                          <Trash2 className="w-3.5 h-3.5" strokeWidth={1.6} />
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
        open={modal.type === 'view'}
        onClose={() => setModal({ type: null, job: null })}
        title={modal.job?.title || 'Job details'}
        subtitle={modal.job?.locationName}
      >
        {modal.job && (
          <div className="space-y-4 text-[14px]">
            <p className="text-ink-secondary leading-relaxed break-words">
              {modal.job.description || 'No description provided.'}
            </p>
            <dl className="grid grid-cols-1 sm:grid-cols-2 gap-4 pt-3 border-t border-stone-hairline">
              <div className="min-w-0">
                <dt className="text-[12px] text-ink-muted">Budget range</dt>
                <dd className="font-mono text-[13px] text-ink-primary mt-0.5 break-words">
                  Rs. {Number(modal.job.budgetMin || 0).toLocaleString()} –{' '}
                  {Number(modal.job.budgetMax || 0).toLocaleString()}
                </dd>
              </div>
              <div className="min-w-0">
                <dt className="text-[12px] text-ink-muted">Status</dt>
                <dd className="mt-1">
                  <StatusBadge status={modal.job.status} />
                </dd>
              </div>
            </dl>
          </div>
        )}
      </Modal>

      <Modal
        open={modal.type === 'edit'}
        onClose={() => setModal({ type: null, job: null })}
        title="Edit job"
        footer={
          <>
            <button
              type="button"
              onClick={() => setModal({ type: null, job: null })}
              className="h-9 px-4 rounded-[10px] border border-stone-hairline bg-stone-surface text-[13px] font-medium text-ink-secondary hover:bg-stone-raised"
            >
              Cancel
            </button>
            <button
              type="submit"
              form="edit-job-form"
              disabled={submitting}
              className="h-9 px-4 rounded-[10px] bg-accent hover:bg-accent-hover text-white text-[13px] font-medium seva-press disabled:opacity-60"
            >
              {submitting ? 'Saving...' : 'Save changes'}
            </button>
          </>
        }
      >
        <form id="edit-job-form" onSubmit={handleSaveEdit} className="space-y-4">
          <div>
            <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
              Title
            </label>
            <input
              type="text"
              value={editForm.title}
              onChange={(e) => setEditForm((f) => ({ ...f, title: e.target.value }))}
              className="w-full h-10 px-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] text-ink-primary focus:outline-none focus:border-accent"
            />
          </div>
          <div>
            <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
              Description
            </label>
            <textarea
              rows={3}
              value={editForm.description}
              onChange={(e) => setEditForm((f) => ({ ...f, description: e.target.value }))}
              className="w-full p-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] text-ink-primary focus:outline-none focus:border-accent"
            />
          </div>
          <div>
            <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
              Status
            </label>
            <select
              value={editForm.status}
              onChange={(e) => setEditForm((f) => ({ ...f, status: e.target.value }))}
              className="w-full h-10 px-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] text-ink-primary focus:outline-none focus:border-accent"
            >
              <option value="OPEN">Open</option>
              <option value="ASSIGNED">Assigned</option>
              <option value="COMPLETED">Completed</option>
              <option value="CANCELLED">Cancelled</option>
            </select>
          </div>
        </form>
      </Modal>

      <Modal
        open={modal.type === 'delete'}
        onClose={() => setModal({ type: null, job: null })}
        title="Delete job"
        subtitle={modal.job?.title}
        footer={
          <>
            <button
              type="button"
              onClick={() => setModal({ type: null, job: null })}
              className="h-9 px-4 rounded-[10px] border border-stone-hairline bg-stone-surface text-[13px] font-medium text-ink-secondary hover:bg-stone-raised"
            >
              Cancel
            </button>
            <button
              type="button"
              disabled={submitting}
              onClick={handleDelete}
              className="h-9 px-4 rounded-[10px] bg-status-danger hover:bg-red-700 text-white text-[13px] font-medium seva-press disabled:opacity-60"
            >
              {submitting ? 'Deleting...' : 'Delete job'}
            </button>
          </>
        }
      >
        <p className="text-[14px] text-ink-secondary leading-relaxed">
          Permanently remove this job post and its associated timeline entries from the platform.
        </p>
      </Modal>
    </div>
  );
}
