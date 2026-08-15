import {
  LayoutDashboard,
  HardHat,
  Users,
  Briefcase,
  LineChart,
  ShieldAlert,
  Settings,
  LogOut,
  X,
} from 'lucide-react';
import { BrandMark } from './BrandMark';

const NAV_GROUPS = [
  {
    label: 'Overview',
    items: [
      { id: 'dashboard', label: 'Dashboard', icon: LayoutDashboard },
      { id: 'analytics', label: 'Analytics', icon: LineChart },
    ],
  },
  {
    label: 'Operations',
    items: [
      { id: 'workers', label: 'Workers', icon: HardHat },
      { id: 'users', label: 'Users', icon: Users },
      { id: 'jobs', label: 'Jobs', icon: Briefcase },
      { id: 'disputes', label: 'Disputes', icon: ShieldAlert },
    ],
  },
  {
    label: 'System',
    items: [{ id: 'settings', label: 'Settings', icon: Settings }],
  },
];

export function Sidebar({
  activePage,
  onNavigate,
  adminUser,
  onLogout,
  pendingWorkers = 0,
  openComplaints = 0,
  mobileOpen = false,
  onCloseMobile,
}) {
  return (
    <>
      {mobileOpen && (
        <div
          className="fixed inset-0 z-30 bg-black/45 lg:hidden animate-seva-backdrop"
          onClick={onCloseMobile}
          aria-hidden="true"
        />
      )}
      <aside
        className={`fixed inset-y-0 left-0 w-60 bg-sidebar-bg border-r border-sidebar-border flex flex-col justify-between px-4 py-5 select-none z-40 overflow-y-auto transition-transform duration-200 lg:translate-x-0 ${
          mobileOpen ? 'translate-x-0' : '-translate-x-full'
        }`}
      >
        <div>
          <div className="px-2 pb-5 border-b border-sidebar-border flex items-center justify-between gap-2">
            <BrandMark light subtitle="Operations desk" />
            <button
              type="button"
              onClick={onCloseMobile}
              className="lg:hidden w-8 h-8 rounded-[8px] flex items-center justify-center text-zinc-400 hover:text-white hover:bg-sidebar-surface"
              aria-label="Close navigation"
            >
              <X className="w-4 h-4" strokeWidth={1.6} />
            </button>
          </div>

        <nav className="mt-5 space-y-6" aria-label="Primary navigation">
          {NAV_GROUPS.map((group) => (
            <div key={group.label}>
              <p className="px-2.5 mb-2 text-[12px] font-normal text-zinc-500">
                {group.label}
              </p>
              <div className="space-y-1">
                {group.items.map((item) => {
                  const Icon = item.icon;
                  const isActive = activePage === item.id;
                  const count =
                    item.id === 'workers'
                      ? pendingWorkers
                      : item.id === 'disputes'
                      ? openComplaints
                      : 0;

                  return (
                    <button
                      key={item.id}
                      type="button"
                      onClick={() => {
                        onNavigate(item.id);
                        onCloseMobile?.();
                      }}
                      className={`w-full h-9 px-2.5 rounded-[8px] flex items-center justify-between text-[14px] transition-colors duration-150 seva-press ${
                        isActive
                          ? 'bg-sidebar-raised text-white font-medium border border-white/8'
                          : 'text-zinc-400 hover:text-zinc-100 hover:bg-sidebar-surface font-normal border border-transparent'
                      }`}
                    >
                      <span className="flex items-center gap-2.5 min-w-0">
                        <Icon
                          className={`w-4 h-4 shrink-0 ${
                            isActive ? 'text-accent' : 'text-zinc-500'
                          }`}
                          strokeWidth={1.6}
                        />
                        <span className="truncate">{item.label}</span>
                      </span>
                      {count > 0 && (
                        <span className="text-[11px] font-mono tabular-nums text-zinc-400 px-1.5 py-0.5 rounded-[5px] bg-sidebar-surface">
                          {count}
                        </span>
                      )}
                    </button>
                  );
                })}
              </div>
            </div>
          ))}
        </nav>
      </div>

      <div className="pt-4 border-t border-sidebar-border space-y-2">
        {adminUser?.fullName && (
          <div className="px-2.5 py-1.5">
            <p className="text-[13px] font-medium text-zinc-200 truncate">
              {adminUser.fullName}
            </p>
            <p className="text-[12px] text-zinc-500 truncate">
              {adminUser.email}
            </p>
          </div>
        )}
        <button
          type="button"
          onClick={onLogout}
          className="w-full h-9 px-2.5 rounded-[8px] flex items-center gap-2.5 text-[14px] text-zinc-400 hover:text-white hover:bg-sidebar-surface transition-colors duration-150 seva-press"
        >
          <LogOut className="w-4 h-4 shrink-0 text-zinc-500" strokeWidth={1.6} />
          <span>Sign out</span>
        </button>
      </div>
      </aside>
    </>
  );
}
