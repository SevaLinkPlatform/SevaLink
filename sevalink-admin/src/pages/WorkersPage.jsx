import { useMemo, useState } from 'react';
import { Search, SlidersHorizontal, FileText, Check, X } from 'lucide-react';
import { PageHeader } from '../components/PageHeader';
import { StatCard } from '../components/StatCard';
import { StatusBadge } from '../components/StatusBadge';
import { Modal } from '../components/Modal';
import { useToast } from '../components/ToastProvider';
import { verifyWorker, rejectWorker, resolveSafeUrl } from '../lib/api';

const REJECTION_REASONS = [
  'Incomplete or unclear NIC document',
  'Missing or expired police clearance report',
  'Mismatched identity information',
  'Unverifiable trade credentials',
  'Other',
];

export function WorkersPage({ workers, loading, error, onReload }) {
  const toast = useToast();
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [minRating, setMinRating] = useState('ALL');
  const [categoryFilter, setCategoryFilter] = useState('ALL');
  const [showFilters, setShowFilters] = useState(false);

  const [verifyTarget, setVerifyTarget] = useState(null);
  const [nicNumber, setNicNumber] = useState('');
  const [idFile, setIdFile] = useState(null);
  const [policeFile, setPoliceFile] = useState(null);
  const [submitting, setSubmitting] = useState(false);

  const [rejectTarget, setRejectTarget] = useState(null);
  const [rejectPreset, setRejectPreset] = useState(REJECTION_REASONS[0]);
  const [customReason, setCustomReason] = useState('');

  const categories = useMemo(() => {
    const set = new Set();
    workers.forEach((w) => {
      const name = w.categoryName || w.category?.name;
      if (name) set.add(name);
    });
    return Array.from(set).sort();
  }, [workers]);

  const counts = useMemo(() => {
    let verified = 0;
    let pending = 0;
    let rejected = 0;
    workers.forEach((w) => {
      const s = String(w.status || '').toUpperCase();
      if (s === 'VERIFIED') verified++;
      else if (s === 'PENDING') pending++;
      else if (s === 'REJECTED') rejected++;
    });
    return { total: workers.length, verified, pending, rejected };
  }, [workers]);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return workers.filter((w) => {
      const status = String(w.status || '').toUpperCase();
      const name = String(w.fullName || w.user?.fullName || '').toLowerCase();
      const email = String(w.email || w.user?.email || '').toLowerCase();
      const cat = String(w.categoryName || w.category?.name || '');
      const rating = Number(w.rating || 0);

      if (statusFilter !== 'ALL' && status !== statusFilter) return false;
      if (categoryFilter !== 'ALL' && cat !== categoryFilter) return false;
      if (minRating !== 'ALL' && rating < Number(minRating)) return false;
      if (q && !name.includes(q) && !email.includes(q) && !cat.toLowerCase().includes(q)) {
        return false;
      }
      return true;
    });
  }, [workers, search, statusFilter, categoryFilter, minRating]);

  async function handleVerifySubmit(e) {
    e.preventDefault();
    if (!nicNumber.trim() || !idFile || !policeFile) {
      toast.error('NIC number, ID document, and police report are required');
      return;
    }
    setSubmitting(true);
    try {
      await verifyWorker(verifyTarget.id, nicNumber.trim(), idFile, policeFile);
      toast.success('Worker verified');
      setVerifyTarget(null);
      setNicNumber('');
      setIdFile(null);
      setPoliceFile(null);
      await onReload();
    } catch (err) {
      toast.error(err.message || 'Verification failed');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleRejectSubmit(e) {
    e.preventDefault();
    const reason = rejectPreset === 'Other' ? customReason.trim() : rejectPreset;
    if (!reason) {
      toast.error('Provide a rejection reason');
      return;
    }
    setSubmitting(true);
    try {
      await rejectWorker(rejectTarget.id, reason);
      toast.success('Worker application rejected');
      setRejectTarget(null);
      setCustomReason('');
      await onReload();
    } catch (err) {
      toast.error(err.message || 'Rejection failed');
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <div className="space-y-6 animate-seva-enter">
      <PageHeader
        title="Workers"
        subtitle="Review NIC credentials, police clearance reports, and active service providers."
      />

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard label="Total workers" value={counts.total} loading={loading} />
        <StatCard label="Verified" value={counts.verified} loading={loading} />
        <StatCard
          label="Pending review"
          value={counts.pending}
          accent={counts.pending > 0}
          loading={loading}
        />
        <StatCard label="Rejected" value={counts.rejected} loading={loading} />
      </div>

      <div className="bg-stone-surface border border-stone-hairline rounded-[14px] overflow-hidden">
        <div className="p-4 border-b border-stone-hairline flex flex-col md:flex-row md:items-center justify-between gap-3">
          <div className="flex items-center gap-2 w-full md:flex-1 md:max-w-md min-w-0">
            <div className="relative flex-1 min-w-0">
              <Search
                className="w-4 h-4 text-ink-muted absolute left-3 top-1/2 -translate-y-1/2"
                strokeWidth={1.6}
              />
              <input
                type="text"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder="Search workers by name, email, or trade"
                className="w-full h-9 pl-9 pr-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[13px] text-ink-primary placeholder:text-ink-muted focus:outline-none focus:border-accent focus:bg-stone-surface transition-colors duration-150"
              />
            </div>
            <button
              type="button"
              onClick={() => setShowFilters((s) => !s)}
              className={`h-9 px-3 rounded-[10px] border text-[13px] font-medium inline-flex items-center gap-1.5 whitespace-nowrap shrink-0 transition-colors duration-150 seva-press ${
                showFilters
                  ? 'bg-accent-soft border-accent-border text-accent'
                  : 'bg-stone-surface border-stone-hairline text-ink-secondary hover:bg-stone-raised'
              }`}
            >
              <SlidersHorizontal className="w-3.5 h-3.5" strokeWidth={1.6} />
              <span>Filters</span>
            </button>
          </div>

          <div className="flex items-center gap-1.5 flex-wrap">
            {['ALL', 'PENDING', 'VERIFIED', 'REJECTED'].map((s) => (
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

        {showFilters && (
          <div className="px-4 py-3 bg-stone-bg/70 border-b border-stone-hairline flex flex-wrap items-center gap-4">
            <label className="flex items-center gap-2 text-[13px] text-ink-secondary">
              <span>Trade</span>
              <select
                value={categoryFilter}
                onChange={(e) => setCategoryFilter(e.target.value)}
                className="h-8 px-2.5 rounded-[8px] bg-stone-surface border border-stone-hairline text-[13px] text-ink-primary"
              >
                <option value="ALL">All trades</option>
                {categories.map((c) => (
                  <option key={c} value={c}>
                    {c}
                  </option>
                ))}
              </select>
            </label>
            <label className="flex items-center gap-2 text-[13px] text-ink-secondary">
              <span>Minimum rating</span>
              <select
                value={minRating}
                onChange={(e) => setMinRating(e.target.value)}
                className="h-8 px-2.5 rounded-[8px] bg-stone-surface border border-stone-hairline text-[13px] text-ink-primary"
              >
                <option value="ALL">Any</option>
                <option value="4.5">4.5+</option>
                <option value="4.0">4.0+</option>
              </select>
            </label>
          </div>
        )}

        {error && (
          <div className="px-5 py-4 text-[13px] text-status-danger bg-status-danger-bg">
            {error}
          </div>
        )}

        <div className="overflow-x-auto">
          <table className="w-full text-left border-collapse">
            <thead>
              <tr className="border-b border-stone-hairline bg-stone-bg/50 text-[12px] font-medium text-ink-muted">
                <th className="py-3 px-4">Worker</th>
                <th className="py-3 px-4">Trade</th>
                <th className="py-3 px-4 text-right">Rating</th>
                <th className="py-3 px-4 text-right">Jobs</th>
                <th className="py-3 px-4">Documents</th>
                <th className="py-3 px-4">Status</th>
                <th className="py-3 px-4 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-stone-hairline text-[14px]">
              {loading ? (
                <tr>
                  <td colSpan={7} className="py-10 text-center text-ink-muted">
                    Loading workers...
                  </td>
                </tr>
              ) : filtered.length === 0 ? (
                <tr>
                  <td colSpan={7} className="py-10 text-center text-ink-muted">
                    No workers match your current filters.
                  </td>
                </tr>
              ) : (
                filtered.map((w) => {
                  const fullName = w.fullName || w.user?.fullName || 'Unnamed';
                  const email = w.email || w.user?.email || '';
                  const category = w.categoryName || w.category?.name || 'Unassigned';
                  const idUrl = resolveSafeUrl(w.verificationDocumentUrl);
                  const policeUrl = resolveSafeUrl(w.policeReportUrl);
                  const status = String(w.status || 'PENDING').toUpperCase();

                  return (
                    <tr
                      key={w.id}
                      className="hover:bg-stone-bg/60 transition-colors duration-150"
                    >
                      <td className="py-3 px-4 max-w-[220px]">
                        <p className="font-medium text-ink-primary truncate" title={fullName}>{fullName}</p>
                        <p className="text-[12px] text-ink-muted truncate" title={email}>{email}</p>
                      </td>
                      <td className="py-3 px-4 max-w-[160px] text-ink-secondary truncate" title={category}>{category}</td>
                      <td className="py-3 px-4 text-right font-mono tabular-nums text-ink-primary">
                        {Number(w.rating || 0).toFixed(1)}
                      </td>
                      <td className="py-3 px-4 text-right font-mono tabular-nums text-ink-secondary">
                        {w.totalJobs ?? 0}
                      </td>
                      <td className="py-3 px-4 whitespace-nowrap">
                        <div className="flex items-center gap-2">
                          {idUrl ? (
                            <a
                              href={idUrl}
                              target="_blank"
                              rel="noopener noreferrer"
                              className="inline-flex items-center gap-1 text-[12px] text-ink-secondary hover:text-accent transition-colors duration-150"
                            >
                              <FileText className="w-3.5 h-3.5" strokeWidth={1.6} />
                              <span>NIC</span>
                            </a>
                          ) : (
                            <span className="text-[12px] text-ink-muted">No NIC</span>
                          )}
                          {policeUrl && (
                            <a
                              href={policeUrl}
                              target="_blank"
                              rel="noopener noreferrer"
                              className="inline-flex items-center gap-1 text-[12px] text-ink-secondary hover:text-accent transition-colors duration-150"
                            >
                              <FileText className="w-3.5 h-3.5" strokeWidth={1.6} />
                              <span>Police</span>
                            </a>
                          )}
                        </div>
                      </td>
                      <td className="py-3 px-4">
                        <StatusBadge status={status} />
                      </td>
                      <td className="py-3 px-4 text-right">
                        <div className="inline-flex items-center gap-1.5">
                          {status !== 'VERIFIED' && (
                            <button
                              type="button"
                              onClick={() => {
                                setVerifyTarget(w);
                                setNicNumber(w.nicNumber || '');
                              }}
                              className="h-8 px-2.5 rounded-[8px] bg-accent hover:bg-accent-hover text-white text-[12px] font-medium inline-flex items-center gap-1 whitespace-nowrap shrink-0 transition-colors duration-150 seva-press"
                            >
                              <Check className="w-3.5 h-3.5" strokeWidth={1.75} />
                              <span>Verify</span>
                            </button>
                          )}
                          {status !== 'REJECTED' && (
                            <button
                              type="button"
                              onClick={() => setRejectTarget(w)}
                              className="h-8 px-2.5 rounded-[8px] bg-stone-surface border border-stone-hairline hover:bg-status-danger-bg hover:text-status-danger hover:border-status-danger/25 text-ink-secondary text-[12px] font-medium inline-flex items-center gap-1 whitespace-nowrap shrink-0 transition-colors duration-150 seva-press"
                            >
                              <X className="w-3.5 h-3.5" strokeWidth={1.75} />
                              <span>Reject</span>
                            </button>
                          )}
                        </div>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </div>

      <Modal
        open={!!verifyTarget}
        onClose={() => setVerifyTarget(null)}
        title="Verify worker credentials"
        subtitle={verifyTarget?.fullName || verifyTarget?.user?.fullName}
        footer={
          <>
            <button
              type="button"
              onClick={() => setVerifyTarget(null)}
              className="h-9 px-4 rounded-[10px] border border-stone-hairline bg-stone-surface text-[13px] font-medium text-ink-secondary hover:bg-stone-raised transition-colors duration-150"
            >
              Cancel
            </button>
            <button
              type="submit"
              form="verify-worker-form"
              disabled={submitting}
              className="h-9 px-4 rounded-[10px] bg-accent hover:bg-accent-hover text-white text-[13px] font-medium transition-colors duration-150 seva-press disabled:opacity-60"
            >
              {submitting ? 'Verifying...' : 'Confirm verification'}
            </button>
          </>
        }
      >
        <form id="verify-worker-form" onSubmit={handleVerifySubmit} className="space-y-4">
          <div>
            <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
              NIC number
            </label>
            <input
              type="text"
              value={nicNumber}
              onChange={(e) => setNicNumber(e.target.value)}
              placeholder="e.g. 199512345678"
              className="w-full h-10 px-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] font-mono text-ink-primary focus:outline-none focus:border-accent"
            />
          </div>
          <div>
            <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
              NIC verification document
            </label>
            <input
              type="file"
              onChange={(e) => setIdFile(e.target.files?.[0] || null)}
              className="w-full text-[13px] text-ink-secondary file:mr-3 file:h-8 file:px-3 file:rounded-[8px] file:border file:border-stone-hairline file:bg-stone-bg file:text-[13px] file:font-medium file:text-ink-primary hover:file:bg-stone-raised"
            />
          </div>
          <div>
            <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
              Police clearance report
            </label>
            <input
              type="file"
              onChange={(e) => setPoliceFile(e.target.files?.[0] || null)}
              className="w-full text-[13px] text-ink-secondary file:mr-3 file:h-8 file:px-3 file:rounded-[8px] file:border file:border-stone-hairline file:bg-stone-bg file:text-[13px] file:font-medium file:text-ink-primary hover:file:bg-stone-raised"
            />
          </div>
        </form>
      </Modal>

      <Modal
        open={!!rejectTarget}
        onClose={() => setRejectTarget(null)}
        title="Reject worker application"
        subtitle={rejectTarget?.fullName || rejectTarget?.user?.fullName}
        footer={
          <>
            <button
              type="button"
              onClick={() => setRejectTarget(null)}
              className="h-9 px-4 rounded-[10px] border border-stone-hairline bg-stone-surface text-[13px] font-medium text-ink-secondary hover:bg-stone-raised transition-colors duration-150"
            >
              Cancel
            </button>
            <button
              type="submit"
              form="reject-worker-form"
              disabled={submitting}
              className="h-9 px-4 rounded-[10px] bg-status-danger hover:bg-red-700 text-white text-[13px] font-medium transition-colors duration-150 seva-press disabled:opacity-60"
            >
              {submitting ? 'Rejecting...' : 'Reject worker'}
            </button>
          </>
        }
      >
        <form id="reject-worker-form" onSubmit={handleRejectSubmit} className="space-y-4">
          <div>
            <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
              Reason
            </label>
            <select
              value={rejectPreset}
              onChange={(e) => setRejectPreset(e.target.value)}
              className="w-full h-10 px-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] text-ink-primary focus:outline-none focus:border-accent"
            >
              {REJECTION_REASONS.map((r) => (
                <option key={r} value={r}>
                  {r}
                </option>
              ))}
            </select>
          </div>
          {rejectPreset === 'Other' && (
            <div>
              <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
                Details
              </label>
              <textarea
                rows={3}
                value={customReason}
                onChange={(e) => setCustomReason(e.target.value)}
                placeholder="Describe why the verification could not be approved"
                className="w-full p-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] text-ink-primary focus:outline-none focus:border-accent"
              />
            </div>
          )}
        </form>
      </Modal>
    </div>
  );
}
