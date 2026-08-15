import { useMemo, useState } from 'react';
import { Search, Eye, Pencil, Ban, CheckCircle2 } from 'lucide-react';
import { PageHeader } from '../components/PageHeader';
import { StatCard } from '../components/StatCard';
import { StatusBadge } from '../components/StatusBadge';
import { Modal } from '../components/Modal';
import { useToast } from '../components/ToastProvider';
import { updateUser } from '../lib/api';

export function UsersPage({ users, loading, onReload }) {
  const toast = useToast();
  const [search, setSearch] = useState('');
  const [filter, setFilter] = useState('ALL');
  const [modal, setModal] = useState({ type: null, user: null });
  const [editForm, setEditForm] = useState({ fullName: '', phoneNumber: '', role: 'CLIENT' });
  const [submitting, setSubmitting] = useState(false);

  const counts = useMemo(() => {
    let clients = 0;
    let workers = 0;
    let blocked = 0;
    users.forEach((u) => {
      if (u.role === 'CLIENT') clients++;
      if (u.role === 'WORKER') workers++;
      if (u.isActive === false) blocked++;
    });
    return { total: users.length, clients, workers, blocked };
  }, [users]);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return users.filter((u) => {
      if (filter === 'CLIENT' && u.role !== 'CLIENT') return false;
      if (filter === 'WORKER' && u.role !== 'WORKER') return false;
      if (filter === 'BLOCKED' && u.isActive !== false) return false;
      if (q) {
        const name = String(u.fullName || '').toLowerCase();
        const email = String(u.email || '').toLowerCase();
        const phone = String(u.phoneNumber || '').toLowerCase();
        if (!name.includes(q) && !email.includes(q) && !phone.includes(q)) return false;
      }
      return true;
    });
  }, [users, search, filter]);

  function openEdit(user) {
    setEditForm({
      fullName: user.fullName || '',
      phoneNumber: user.phoneNumber || '',
      role: user.role || 'CLIENT',
    });
    setModal({ type: 'edit', user });
  }

  async function handleSaveEdit(e) {
    e.preventDefault();
    setSubmitting(true);
    try {
      await updateUser(modal.user.id, editForm);
      toast.success('User updated');
      setModal({ type: null, user: null });
      await onReload();
    } catch (err) {
      toast.error(err.message || 'Failed to update user');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleToggleActive() {
    const user = modal.user;
    const nextActive = user.isActive === false;
    setSubmitting(true);
    try {
      await updateUser(user.id, { isActive: nextActive });
      toast.success(nextActive ? 'User restored' : 'User blocked');
      setModal({ type: null, user: null });
      await onReload();
    } catch (err) {
      toast.error(err.message || 'Failed to update account status');
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <div className="space-y-6 animate-seva-enter">
      <PageHeader
        title="Users"
        subtitle="Manage client and worker accounts, roles, and access status."
      />

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard label="Total accounts" value={counts.total} loading={loading} />
        <StatCard label="Clients" value={counts.clients} loading={loading} />
        <StatCard label="Workers" value={counts.workers} loading={loading} />
        <StatCard label="Blocked" value={counts.blocked} loading={loading} />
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
              placeholder="Search users by name, email, or phone"
              className="w-full h-9 pl-9 pr-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[13px] text-ink-primary placeholder:text-ink-muted focus:outline-none focus:border-accent focus:bg-stone-surface transition-colors duration-150"
            />
          </div>

          <div className="flex items-center gap-1.5 flex-wrap">
            {[
              { id: 'ALL', label: 'All' },
              { id: 'CLIENT', label: 'Clients' },
              { id: 'WORKER', label: 'Workers' },
              { id: 'BLOCKED', label: 'Blocked' },
            ].map((tab) => (
              <button
                key={tab.id}
                type="button"
                onClick={() => setFilter(tab.id)}
                className={`h-8 px-3 rounded-[8px] text-[13px] font-medium transition-colors duration-150 ${
                  filter === tab.id
                    ? 'bg-ink-primary text-white'
                    : 'bg-stone-bg text-ink-secondary hover:bg-stone-raised'
                }`}
              >
                {tab.label}
              </button>
            ))}
          </div>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full text-left border-collapse">
            <thead>
              <tr className="border-b border-stone-hairline bg-stone-bg/50 text-[12px] font-medium text-ink-muted">
                <th className="py-3 px-4">Name</th>
                <th className="py-3 px-4">Phone</th>
                <th className="py-3 px-4">Role</th>
                <th className="py-3 px-4">Status</th>
                <th className="py-3 px-4 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-stone-hairline text-[14px]">
              {loading ? (
                <tr>
                  <td colSpan={5} className="py-10 text-center text-ink-muted">
                    Loading users...
                  </td>
                </tr>
              ) : filtered.length === 0 ? (
                <tr>
                  <td colSpan={5} className="py-10 text-center text-ink-muted">
                    No users found.
                  </td>
                </tr>
              ) : (
                filtered.map((u) => {
                  const active = u.isActive !== false;
                  return (
                    <tr
                      key={u.id}
                      className="hover:bg-stone-bg/60 transition-colors duration-150"
                    >
                      <td className="py-3 px-4 max-w-[220px]">
                        <p className="font-medium text-ink-primary truncate" title={u.fullName || 'Unnamed'}>{u.fullName || 'Unnamed'}</p>
                        <p className="text-[12px] text-ink-muted truncate" title={u.email}>{u.email}</p>
                      </td>
                      <td className="py-3 px-4 font-mono text-[13px] text-ink-secondary whitespace-nowrap">
                        {u.phoneNumber || '—'}
                      </td>
                      <td className="py-3 px-4">
                        <StatusBadge status={u.role} />
                      </td>
                      <td className="py-3 px-4">
                        <StatusBadge status={active ? 'ACTIVE' : 'BLOCKED'} />
                      </td>
                      <td className="py-3 px-4 text-right">
                        <div className="inline-flex items-center gap-1.5">
                          <button
                            type="button"
                            onClick={() => setModal({ type: 'view', user: u })}
                            className="h-8 w-8 rounded-[8px] border border-stone-hairline bg-stone-surface hover:bg-stone-raised text-ink-secondary inline-flex items-center justify-center transition-colors duration-150"
                            title="View user"
                          >
                            <Eye className="w-3.5 h-3.5" strokeWidth={1.6} />
                          </button>
                          <button
                            type="button"
                            onClick={() => openEdit(u)}
                            className="h-8 w-8 rounded-[8px] border border-stone-hairline bg-stone-surface hover:bg-stone-raised text-ink-secondary inline-flex items-center justify-center transition-colors duration-150"
                            title="Edit user"
                          >
                            <Pencil className="w-3.5 h-3.5" strokeWidth={1.6} />
                          </button>
                          <button
                            type="button"
                            onClick={() => setModal({ type: 'block', user: u })}
                            className={`h-8 w-8 rounded-[8px] border inline-flex items-center justify-center transition-colors duration-150 ${
                              active
                                ? 'border-stone-hairline bg-stone-surface text-ink-secondary hover:bg-status-danger-bg hover:text-status-danger'
                                : 'border-status-positive/25 bg-status-positive-bg text-status-positive'
                            }`}
                            title={active ? 'Block user' : 'Unblock user'}
                          >
                            {active ? (
                              <Ban className="w-3.5 h-3.5" strokeWidth={1.6} />
                            ) : (
                              <CheckCircle2 className="w-3.5 h-3.5" strokeWidth={1.6} />
                            )}
                          </button>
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
        open={modal.type === 'view'}
        onClose={() => setModal({ type: null, user: null })}
        title="Account details"
        subtitle={modal.user?.email}
      >
        {modal.user && (
          <dl className="grid grid-cols-1 sm:grid-cols-2 gap-4 text-[14px]">
            <div className="min-w-0">
              <dt className="text-[12px] text-ink-muted">Full name</dt>
              <dd className="font-medium text-ink-primary mt-0.5 break-words">{modal.user.fullName}</dd>
            </div>
            <div className="min-w-0">
              <dt className="text-[12px] text-ink-muted">Phone</dt>
              <dd className="font-mono text-[13px] text-ink-primary mt-0.5 break-all">
                {modal.user.phoneNumber || '—'}
              </dd>
            </div>
            <div className="min-w-0">
              <dt className="text-[12px] text-ink-muted">Role</dt>
              <dd className="mt-1">
                <StatusBadge status={modal.user.role} />
              </dd>
            </div>
            <div className="min-w-0">
              <dt className="text-[12px] text-ink-muted">Status</dt>
              <dd className="mt-1">
                <StatusBadge status={modal.user.isActive !== false ? 'ACTIVE' : 'BLOCKED'} />
              </dd>
            </div>
            <div className="sm:col-span-2 min-w-0">
              <dt className="text-[12px] text-ink-muted">Location</dt>
              <dd className="text-ink-secondary mt-0.5 break-words">{modal.user.location || 'Not set'}</dd>
            </div>
          </dl>
        )}
      </Modal>

      <Modal
        open={modal.type === 'edit'}
        onClose={() => setModal({ type: null, user: null })}
        title="Edit user"
        subtitle={modal.user?.email}
        footer={
          <>
            <button
              type="button"
              onClick={() => setModal({ type: null, user: null })}
              className="h-9 px-4 rounded-[10px] border border-stone-hairline bg-stone-surface text-[13px] font-medium text-ink-secondary hover:bg-stone-raised"
            >
              Cancel
            </button>
            <button
              type="submit"
              form="edit-user-form"
              disabled={submitting}
              className="h-9 px-4 rounded-[10px] bg-accent hover:bg-accent-hover text-white text-[13px] font-medium seva-press disabled:opacity-60"
            >
              {submitting ? 'Saving...' : 'Save changes'}
            </button>
          </>
        }
      >
        <form id="edit-user-form" onSubmit={handleSaveEdit} className="space-y-4">
          <div>
            <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
              Full name
            </label>
            <input
              type="text"
              value={editForm.fullName}
              onChange={(e) => setEditForm((f) => ({ ...f, fullName: e.target.value }))}
              className="w-full h-10 px-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] text-ink-primary focus:outline-none focus:border-accent"
            />
          </div>
          <div>
            <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
              Phone number
            </label>
            <input
              type="text"
              value={editForm.phoneNumber}
              onChange={(e) => setEditForm((f) => ({ ...f, phoneNumber: e.target.value }))}
              className="w-full h-10 px-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] font-mono text-ink-primary focus:outline-none focus:border-accent"
            />
          </div>
          <div>
            <label className="block text-[13px] font-medium text-ink-secondary mb-1.5">
              Role
            </label>
            <select
              value={editForm.role}
              onChange={(e) => setEditForm((f) => ({ ...f, role: e.target.value }))}
              className="w-full h-10 px-3 rounded-[10px] bg-stone-bg border border-stone-hairline text-[14px] text-ink-primary focus:outline-none focus:border-accent"
            >
              <option value="CLIENT">Client</option>
              <option value="WORKER">Worker</option>
              <option value="ADMIN">Admin</option>
            </select>
          </div>
        </form>
      </Modal>

      <Modal
        open={modal.type === 'block'}
        onClose={() => setModal({ type: null, user: null })}
        title={modal.user?.isActive === false ? 'Restore account' : 'Block account'}
        subtitle={modal.user?.fullName}
        footer={
          <>
            <button
              type="button"
              onClick={() => setModal({ type: null, user: null })}
              className="h-9 px-4 rounded-[10px] border border-stone-hairline bg-stone-surface text-[13px] font-medium text-ink-secondary hover:bg-stone-raised"
            >
              Cancel
            </button>
            <button
              type="button"
              disabled={submitting}
              onClick={handleToggleActive}
              className={`h-9 px-4 rounded-[10px] text-white text-[13px] font-medium seva-press disabled:opacity-60 ${
                modal.user?.isActive === false
                  ? 'bg-status-positive hover:bg-green-800'
                  : 'bg-status-danger hover:bg-red-700'
              }`}
            >
              {submitting
                ? 'Updating...'
                : modal.user?.isActive === false
                ? 'Restore access'
                : 'Block account'}
            </button>
          </>
        }
      >
        <p className="text-[14px] text-ink-secondary leading-relaxed">
          {modal.user?.isActive === false
            ? 'This will re-enable sign-in and platform access for this user.'
            : 'This user will no longer be able to access SevaLink until restored by an administrator.'}
        </p>
      </Modal>
    </div>
  );
}
