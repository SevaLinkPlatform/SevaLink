import logoImg from '../assets/logo.png';

export function BrandMark({ compact = false, light = false, subtitle = null }) {
  return (
    <div className="flex items-center gap-3 select-none">
      <img
        src={logoImg}
        alt="SevaLink"
        className="w-8 h-8 rounded-[8px] object-cover shrink-0"
      />
      {!compact && (
        <div className="flex flex-col leading-none">
          <span
            className={`text-[17px] font-semibold tracking-[-0.01em] ${
              light ? 'text-white' : 'text-ink-primary'
            }`}
          >
            SevaLink
          </span>
          {subtitle && (
            <span
              className={`text-[12px] mt-1 ${
                light ? 'text-zinc-400' : 'text-ink-muted'
              }`}
            >
              {subtitle}
            </span>
          )}
        </div>
      )}
    </div>
  );
}
