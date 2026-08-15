import { useCallback, useEffect, useState } from 'react';
import { Menu } from 'lucide-react';
import { Sidebar } from './components/Sidebar';
import { BrandMark } from './components/BrandMark';
import { useToast } from './components/ToastProvider';
import { DashboardPage } from './pages/DashboardPage';
import { WorkersPage } from './pages/WorkersPage';
import { UsersPage } from './pages/UsersPage';
import { JobsPage } from './pages/JobsPage';
import { AnalyticsPage } from './pages/AnalyticsPage';
import { DisputesPage } from './pages/DisputesPage';
import { SettingsPage } from './pages/SettingsPage';
import {
  getCurrentUser,
  getAdminDashboardStats,
  getAdminWorkers,
  getAllUsers,
  getAllJobs,
  getAdminComplaints,
} from './lib/api';

export default function App({ onLogout }) {
  const toast = useToast();
  const [activePage, setActivePage] = useState('dashboard');
  const [mobileNavOpen, setMobileNavOpen] = useState(false);
  const [adminUser, setAdminUser] = useState(null);

  const [stats, setStats] = useState({
    totalUsers: 0,
    totalWorkers: 0,
    totalJobs: 0,
    onlineUsers: 0,
  });
  const [statsLoading, setStatsLoading] = useState(true);

  const [workers, setWorkers] = useState([]);
  const [workersLoading, setWorkersLoading] = useState(true);
  const [workersError, setWorkersError] = useState('');

  const [users, setUsers] = useState([]);
  const [usersLoading, setUsersLoading] = useState(true);

  const [jobs, setJobs] = useState([]);
  const [jobsLoading, setJobsLoading] = useState(true);

  const [complaints, setComplaints] = useState([]);
  const [complaintsLoading, setComplaintsLoading] = useState(true);

  const loadProfile = useCallback(async () => {
    try {
      const me = await getCurrentUser();
      setAdminUser(me);
    } catch {
      // Handled gracefully if token expired
    }
  }, []);

  const loadStats = useCallback(async () => {
    try {
      const data = await getAdminDashboardStats();
      setStats(data);
    } catch (err) {
      toast.error(err.message || 'Could not load dashboard stats');
    } finally {
      setStatsLoading(false);
    }
  }, [toast]);

  const loadWorkers = useCallback(async () => {
    try {
      setWorkersError('');
      const data = await getAdminWorkers();
      setWorkers(Array.isArray(data) ? data : []);
    } catch (err) {
      setWorkersError(err.message || 'Failed to load workers');
    } finally {
      setWorkersLoading(false);
    }
  }, []);

  const loadUsers = useCallback(async () => {
    try {
      const data = await getAllUsers();
      setUsers(Array.isArray(data) ? data : []);
    } catch (err) {
      toast.error(err.message || 'Failed to load users');
    } finally {
      setUsersLoading(false);
    }
  }, [toast]);

  const loadJobs = useCallback(async () => {
    try {
      const data = await getAllJobs();
      setJobs(Array.isArray(data) ? data : []);
    } catch (err) {
      toast.error(err.message || 'Failed to load jobs');
    } finally {
      setJobsLoading(false);
    }
  }, [toast]);

  const loadComplaints = useCallback(async () => {
    try {
      const data = await getAdminComplaints();
      setComplaints(Array.isArray(data) ? data : []);
    } catch (err) {
      toast.error(err.message || 'Failed to load complaints');
    } finally {
      setComplaintsLoading(false);
    }
  }, [toast]);

  const refreshAll = useCallback(async () => {
    await Promise.all([
      loadProfile(),
      loadStats(),
      loadWorkers(),
      loadUsers(),
      loadJobs(),
      loadComplaints(),
    ]);
  }, [loadProfile, loadStats, loadWorkers, loadUsers, loadJobs, loadComplaints]);

  useEffect(() => {
    let active = true;
    async function bootstrap() {
      if (!active) return;
      await Promise.all([
        loadProfile(),
        loadStats(),
        loadWorkers(),
        loadUsers(),
        loadJobs(),
        loadComplaints(),
      ]);
    }
    bootstrap();
    return () => {
      active = false;
    };
  }, [loadProfile, loadStats, loadWorkers, loadUsers, loadJobs, loadComplaints]);

  const pendingWorkers = workers.filter(
    (w) => String(w.status || '').toUpperCase() === 'PENDING'
  ).length;
  const openComplaints = complaints.filter(
    (c) => String(c.status || '').toUpperCase() === 'PENDING'
  ).length;

  return (
    <div className="min-h-screen bg-stone-bg text-ink-primary flex flex-col lg:flex-row">
      <Sidebar
        activePage={activePage}
        onNavigate={setActivePage}
        adminUser={adminUser}
        onLogout={onLogout}
        pendingWorkers={pendingWorkers}
        openComplaints={openComplaints}
        mobileOpen={mobileNavOpen}
        onCloseMobile={() => setMobileNavOpen(false)}
      />

      <div className="lg:hidden sticky top-0 z-20 h-14 px-4 bg-stone-surface border-b border-stone-hairline flex items-center justify-between">
        <BrandMark subtitle="Operations desk" />
        <button
          type="button"
          onClick={() => setMobileNavOpen(true)}
          className="w-9 h-9 rounded-[8px] border border-stone-hairline flex items-center justify-center text-ink-primary hover:bg-stone-raised"
          aria-label="Open navigation"
        >
          <Menu className="w-4 h-4" strokeWidth={1.75} />
        </button>
      </div>

      <main className="flex-1 lg:ml-60 min-w-0">
        <div className="max-w-[1440px] mx-auto px-4 sm:px-6 lg:px-8 py-6 lg:py-8">
          {activePage === 'dashboard' && (
            <DashboardPage
              stats={stats}
              statsLoading={statsLoading}
              workers={workers}
              jobs={jobs}
              complaints={complaints}
              onNavigate={setActivePage}
              onRefresh={refreshAll}
            />
          )}
          {activePage === 'workers' && (
            <WorkersPage
              workers={workers}
              loading={workersLoading}
              error={workersError}
              onReload={loadWorkers}
            />
          )}
          {activePage === 'users' && (
            <UsersPage users={users} loading={usersLoading} onReload={loadUsers} />
          )}
          {activePage === 'jobs' && (
            <JobsPage jobs={jobs} loading={jobsLoading} onReload={loadJobs} />
          )}
          {activePage === 'analytics' && (
            <AnalyticsPage
              users={users}
              workers={workers}
              jobs={jobs}
              complaints={complaints}
            />
          )}
          {activePage === 'disputes' && (
            <DisputesPage
              complaints={complaints}
              loading={complaintsLoading}
              onReload={loadComplaints}
            />
          )}
          {activePage === 'settings' && (
            <SettingsPage
              key={adminUser?.id || 'admin'}
              adminUser={adminUser}
              onProfileUpdated={loadProfile}
            />
          )}
        </div>
      </main>
    </div>
  );
}
