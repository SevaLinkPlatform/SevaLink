export function PageHeader({ title, subtitle, action }) {
  return (
    <header className="flex flex-col sm:flex-row sm:items-end justify-between gap-4 pb-6 border-b border-stone-hairline">
      <div className="min-w-0">
        <h1 className="text-[24px] sm:text-[28px] font-medium tracking-[-0.02em] text-ink-primary leading-tight break-words">
          {title}
        </h1>
        {subtitle && (
          <p className="text-[14px] text-ink-secondary mt-1 break-words">{subtitle}</p>
        )}
      </div>
      {action && <div className="shrink-0">{action}</div>}
    </header>
  );
}
