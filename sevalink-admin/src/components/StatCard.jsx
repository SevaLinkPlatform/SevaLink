export function StatCard({ label, value, meta, accent = false, loading = false }) {
  return (
    <div className="min-w-0 bg-stone-surface border border-stone-hairline rounded-[14px] px-5 py-4 flex flex-col justify-between min-h-[108px]">
      <span className="text-[13px] font-normal text-ink-secondary truncate" title={label}>
        {label}
      </span>
      {loading ? (
        <div className="h-8 w-20 rounded-[6px] bg-stone-raised mt-2" />
      ) : (
        <div
          title={String(value)}
          className={`text-[22px] xl:text-[26px] font-medium leading-tight tracking-[-0.02em] tabular-nums font-mono mt-2 truncate ${
            accent ? 'text-accent' : 'text-ink-primary'
          }`}
        >
          {value}
        </div>
      )}
      {meta && (
        <span className="text-[12px] text-ink-muted mt-2 truncate" title={meta}>
          {meta}
        </span>
      )}
    </div>
  );
}
