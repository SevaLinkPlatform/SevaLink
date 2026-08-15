import { useMemo } from 'react';
import {
  ResponsiveContainer,
  BarChart,
  Bar,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
} from 'recharts';
import { Star } from 'lucide-react';
import { PageHeader } from '../components/PageHeader';
import { StatCard } from '../components/StatCard';
import { StatusBadge } from '../components/StatusBadge';

export function AnalyticsPage({ users, workers, jobs, complaints }) {
  const summary = useMemo(() => {
    const estimatedRevenue = jobs
      .filter((j) => String(j.status || '').toUpperCase() === 'COMPLETED')
      .reduce((sum, j) => sum + Number(j.budgetMax || j.budgetMin || 0), 0);

    const resolvedComplaints = complaints.filter(
      (c) => String(c.status || '').toUpperCase() === 'RESOLVED'
    ).length;

    const categoryCounts = new Map();
    jobs.forEach((j) => {
      const cat = j.categoryName || j.category?.name || 'Other';
      categoryCounts.set(cat, (categoryCounts.get(cat) || 0) + 1);
    });

    const jobsByCategory = Array.from(categoryCounts.entries())
      .map(([name, count]) => ({ name, count }))
      .sort((a, b) => b.count - a.count)
      .slice(0, 7);

    const topWorkers = [...workers]
      .sort((a, b) => Number(b.totalJobs || 0) - Number(a.totalJobs || 0))
      .slice(0, 5);

    const statusBreakdown = ['OPEN', 'ASSIGNED', 'COMPLETED', 'CANCELLED'].map((status) => ({
      status,
      count: jobs.filter((j) => String(j.status || '').toUpperCase() === status).length,
    }));

    return {
      estimatedRevenue,
      resolvedComplaints,
      jobsByCategory,
      topWorkers,
      statusBreakdown,
    };
  }, [workers, jobs, complaints]);

  const maxStatusCount = Math.max(1, ...summary.statusBreakdown.map((s) => s.count));

  return (
    <div className="space-y-6 animate-seva-enter">
      <PageHeader
        title="Analytics"
        subtitle="Live platform metrics computed from active users, jobs, and resolved disputes."
      />

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard label="Registered users" value={users.length.toLocaleString()} />
        <StatCard label="Total jobs" value={jobs.length.toLocaleString()} />
        <StatCard
          label="Completed job volume"
          value={`Rs. ${summary.estimatedRevenue.toLocaleString()}`}
          accent
        />
        <StatCard
          label="Disputes resolved"
          value={`${summary.resolvedComplaints} / ${complaints.length}`}
        />
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <section className="lg:col-span-2 bg-stone-surface border border-stone-hairline rounded-[14px] p-5">
          <div className="mb-4">
            <h2 className="text-[15px] font-medium text-ink-primary">
              Jobs by trade category
            </h2>
            <p className="text-[12px] text-ink-muted mt-0.5">
              Distribution across the top active service categories
            </p>
          </div>
          <div className="h-[300px] w-full">
            {summary.jobsByCategory.length === 0 ? (
              <div className="h-full flex items-center justify-center text-[14px] text-ink-muted">
                No job category data yet.
              </div>
            ) : (
              <ResponsiveContainer width="100%" height="100%">
                <BarChart
                  data={summary.jobsByCategory}
                  margin={{ top: 8, right: 12, left: 0, bottom: 0 }}
                >
                  <CartesianGrid stroke="#E5E3DD" strokeDasharray="3 3" vertical={false} />
                  <XAxis
                    dataKey="name"
                    tick={{ fill: '#71717A', fontSize: 12 }}
                    tickFormatter={(v) => (String(v).length > 10 ? `${String(v).slice(0, 9)}…` : v)}
                    axisLine={{ stroke: '#E5E3DD' }}
                    tickLine={false}
                  />
                  <YAxis
                    allowDecimals={false}
                    tick={{ fill: '#71717A', fontSize: 12, fontFamily: 'JetBrains Mono' }}
                    axisLine={false}
                    tickLine={false}
                  />
                  <Tooltip
                    cursor={{ fill: '#F0EEE9' }}
                    contentStyle={{
                      backgroundColor: '#FFFFFF',
                      border: '1px solid #E5E3DD',
                      borderRadius: '10px',
                      fontSize: '13px',
                    }}
                  />
                  <Bar dataKey="count" fill="#D94111" radius={[6, 6, 0, 0]} maxBarSize={44} />
                </BarChart>
              </ResponsiveContainer>
            )}
          </div>
        </section>

        <section className="bg-stone-surface border border-stone-hairline rounded-[14px] p-5 flex flex-col justify-between">
          <div>
            <h2 className="text-[15px] font-medium text-ink-primary">
              Job status breakdown
            </h2>
            <p className="text-[12px] text-ink-muted mt-0.5">
              Share of posted requests by lifecycle stage
            </p>
            <div className="mt-5 space-y-4">
              {summary.statusBreakdown.map((item) => {
                const pct = Math.round((item.count / maxStatusCount) * 100);
                return (
                  <div key={item.status}>
                    <div className="flex items-center justify-between text-[13px] mb-1.5">
                      <StatusBadge status={item.status} />
                      <span className="font-mono tabular-nums text-ink-primary">
                        {item.count}
                      </span>
                    </div>
                    <div className="h-2 rounded-full bg-stone-raised overflow-hidden">
                      <div
                        className="h-full rounded-full bg-accent transition-[width] duration-300"
                        style={{ width: `${pct}%` }}
                      />
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        </section>
      </div>

      <section className="bg-stone-surface border border-stone-hairline rounded-[14px] overflow-hidden">
        <div className="px-5 py-4 border-b border-stone-hairline">
          <h2 className="text-[15px] font-medium text-ink-primary">
            Most active workers
          </h2>
          <p className="text-[12px] text-ink-muted mt-0.5">
            Ranked by completed jobs from live platform records
          </p>
        </div>
        {summary.topWorkers.length === 0 ? (
          <p className="px-5 py-8 text-center text-[14px] text-ink-muted">
            No worker activity recorded yet.
          </p>
        ) : (
          <div className="divide-y divide-stone-hairline">
            {summary.topWorkers.map((w) => (
              <div
                key={w.id}
                className="px-5 py-3.5 flex items-center justify-between gap-4"
              >
                <div className="min-w-0">
                  <p className="text-[14px] font-medium text-ink-primary truncate">
                    {w.fullName || w.user?.fullName || 'Worker'}
                  </p>
                  <p className="text-[12px] text-ink-muted truncate">
                    {w.categoryName || w.category?.name || 'General trade'}
                  </p>
                </div>
                <div className="flex items-center gap-5 text-[13px] font-mono tabular-nums shrink-0">
                  <span className="inline-flex items-center gap-1 text-ink-secondary">
                    <Star className="w-3.5 h-3.5 text-accent" strokeWidth={1.6} />
                    {Number(w.rating || 0).toFixed(1)}
                  </span>
                  <span className="text-ink-primary">{w.totalJobs ?? 0} jobs</span>
                </div>
              </div>
            ))}
          </div>
        )}
      </section>
    </div>
  );
}
