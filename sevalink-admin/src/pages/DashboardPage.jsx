import { ArrowRight, RefreshCw } from 'lucide-react';
import { PageHeader } from '../components/PageHeader';
import { StatCard } from '../components/StatCard';
import { StatusBadge } from '../components/StatusBadge';

export function DashboardPage({
  stats,
  statsLoading,
  workers,
  jobs,
  complaints,
  onNavigate,
  onRefresh,
}) {
  const pendingWorkers = workers.filter(
    (w) => String(w.status || '').toUpperCase() === 'PENDING'
  );
  const openComplaints = complaints.filter(
    (c) => String(c.status || '').toUpperCase() === 'PENDING'
  );
  const recentJobs = jobs.slice(0, 5);

  return (
    <div className="space-y-6 animate-seva-enter">
      <PageHeader
        title="Operations overview"
        subtitle="Live platform counts, pending verifications, and recent service requests."
        action={
          <button
            type="button"
            onClick={onRefresh}
            className="h-9 px-3.5 rounded-[10px] bg-stone-surface border border-stone-hairline text-[13px] font-medium text-ink-primary hover:bg-stone-raised transition-colors duration-150 inline-flex items-center gap-2 seva-press"
          >
            <RefreshCw className="w-3.5 h-3.5 text-ink-muted" strokeWidth={1.6} />
            <span>Refresh</span>
          </button>
        }
      />

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard
          label="Total users"
          value={stats.totalUsers.toLocaleString()}
          meta="Registered accounts"
          loading={statsLoading}
        />
        <StatCard
          label="Registered workers"
          value={stats.totalWorkers.toLocaleString()}
          meta={`${pendingWorkers.length} awaiting KYC review`}
          accent={pendingWorkers.length > 0}
          loading={statsLoading}
        />
        <StatCard
          label="Total jobs"
          value={stats.totalJobs.toLocaleString()}
          meta="Posted across all trades"
          loading={statsLoading}
        />
        <StatCard
          label="Active sessions"
          value={stats.onlineUsers.toLocaleString()}
          meta="Logged in within 10 min"
          loading={statsLoading}
        />
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <section className="lg:col-span-2 bg-stone-surface border border-stone-hairline rounded-[14px] overflow-hidden">
          <div className="flex items-center justify-between px-5 py-4 border-b border-stone-hairline">
            <h2 className="text-[15px] font-medium text-ink-primary">
              Recent jobs
            </h2>
            <button
              type="button"
              onClick={() => onNavigate('jobs')}
              className="text-[13px] text-ink-secondary hover:text-accent inline-flex items-center gap-1 transition-colors duration-150"
            >
              <span>View all</span>
              <ArrowRight className="w-3.5 h-3.5" strokeWidth={1.6} />
            </button>
          </div>
          {recentJobs.length === 0 ? (
            <p className="px-5 py-10 text-center text-[14px] text-ink-muted">
              No jobs recorded yet.
            </p>
          ) : (
            <div className="divide-y divide-stone-hairline">
              {recentJobs.map((job) => (
                <div
                  key={job.id}
                  className="px-5 py-3.5 flex items-center justify-between gap-4 hover:bg-stone-bg/60 transition-colors duration-150"
                >
                  <div className="min-w-0">
                    <p className="text-[14px] font-medium text-ink-primary truncate">
                      {job.title || `Job #${job.id}`}
                    </p>
                    <p className="text-[12px] text-ink-muted truncate mt-0.5">
                      {job.categoryName || job.category?.name || 'General'} ·{' '}
                      {job.locationName || 'Location unspecified'}
                    </p>
                  </div>
                  <div className="flex items-center gap-3 shrink-0">
                    <span className="text-[13px] font-mono tabular-nums text-ink-secondary">
                      Rs. {Number(job.budgetMax || job.budgetMin || 0).toLocaleString()}
                    </span>
                    <StatusBadge status={job.status} />
                  </div>
                </div>
              ))}
            </div>
          )}
        </section>

        <section className="bg-stone-surface border border-stone-hairline rounded-[14px] p-5 flex flex-col justify-between gap-5">
          <div>
            <h2 className="text-[15px] font-medium text-ink-primary">
              Attention queue
            </h2>
            <p className="text-[13px] text-ink-muted mt-1">
              Items requiring administrator review.
            </p>

            <div className="mt-4 space-y-2.5">
              <button
                type="button"
                onClick={() => onNavigate('workers')}
                className="w-full px-4 py-3 rounded-[10px] bg-stone-bg hover:bg-stone-raised border border-stone-hairline flex items-center justify-between text-left transition-colors duration-150 seva-press"
              >
                <div className="min-w-0 pr-3">
                  <p className="text-[14px] font-medium text-ink-primary truncate">
                    Worker KYC queue
                  </p>
                  <p className="text-[12px] text-ink-muted truncate">
                    NIC and police report review
                  </p>
                </div>
                <span className="text-[18px] font-mono font-medium tabular-nums text-accent">
                  {pendingWorkers.length}
                </span>
              </button>

              <button
                type="button"
                onClick={() => onNavigate('disputes')}
                className="w-full px-4 py-3 rounded-[10px] bg-stone-bg hover:bg-stone-raised border border-stone-hairline flex items-center justify-between text-left transition-colors duration-150 seva-press"
              >
                <div className="min-w-0 pr-3">
                  <p className="text-[14px] font-medium text-ink-primary truncate">
                    Open disputes
                  </p>
                  <p className="text-[12px] text-ink-muted truncate">
                    Pending client or worker complaints
                  </p>
                </div>
                <span className="text-[18px] font-mono font-medium tabular-nums text-ink-primary">
                  {openComplaints.length}
                </span>
              </button>
            </div>
          </div>

          <button
            type="button"
            onClick={() => onNavigate('analytics')}
            className="w-full h-10 rounded-[10px] bg-accent hover:bg-accent-hover text-white text-[13px] font-medium transition-colors duration-150 seva-press"
          >
            Open platform analytics
          </button>
        </section>
      </div>
    </div>
  );
}
