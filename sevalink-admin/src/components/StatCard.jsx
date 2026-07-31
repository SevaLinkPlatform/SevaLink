export function StatCard({ label, value, meta, accent = false, loading = false }) {
  return (
    <div className="bg-stone-surface border border-stone-hairline rounded-[14px] px-5 py-4 flex flex-col justify-between min-h-[108px]">
      <span className="text-[13px] font-normal text-ink-secondary">{label}</span>
      {loading ? (
        <div className="h-8 w-20 rounded-[6px] bg-stone-raised mt-2" />
      ) : (
        <div
          className={`text-[28px] font-medium leading-none tracking-[-0.02em] tabular-nums font-mono mt-2 ${
            accent ? 'text-accent' : 'text-ink-primary'
          }`}
        >
          {value}
        </div>
      )}
      {meta && (
        <span className="text-[12px] text-ink-muted mt-2">{meta}</span>
      )}
    </div>
  );
}
