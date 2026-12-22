const BASE = import.meta.env.VITE_API_BASE || 'http://localhost:8080';

function authHeaders() {
  const token = localStorage.getItem('accessToken');
  return token ? { Authorization: `Bearer ${token}` } : {};
}

export function clearSession() {
  localStorage.removeItem('accessToken');
  localStorage.removeItem('refreshToken');
}

async function parseJsonSafe(res) {
  return res.json().catch(() => ({}));
}

export async function login(identifier, password) {
  const res = await fetch(`${BASE}/api/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ identifier, password }),
  });
  const body = await parseJsonSafe(res);
  if (!res.ok) {
    throw new Error(body?.message || 'Sign in failed');
  }
  const auth = body.data;
  localStorage.setItem('accessToken', auth.accessToken);
  localStorage.setItem('refreshToken', auth.refreshToken);
  return auth.user;
}

export async function forgotPassword(email) {
  const res = await fetch(`${BASE}/api/auth/forgot-password`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email }),
  });
  const body = await parseJsonSafe(res);
  if (!res.ok || body?.success === false) {
    throw new Error(body?.message || 'Could not send reset code');
  }
  return body?.message || 'Reset code sent to your email';
}

export async function resetPassword(token, newPassword) {
  const res = await fetch(`${BASE}/api/auth/reset-password`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ token, newPassword }),
  });
  const body = await parseJsonSafe(res);
  if (!res.ok) {
    throw new Error(body?.message || 'Password reset failed');
  }
  return body.message || 'Password updated';
}

export async function getCurrentUser() {
  const res = await fetch(`${BASE}/api/auth/me`, {
    headers: { ...authHeaders() },
  });
  if (!res.ok) throw new Error('Unauthorized');
  const wrapper = await res.json();
  return wrapper.data;
}

export async function getAdminDashboardStats() {
  const res = await fetch(`${BASE}/api/admin/dashboard`, {
    headers: { ...authHeaders() },
  });
  const body = await parseJsonSafe(res);
  if (!res.ok || body?.success === false) {
    throw new Error(body?.message || 'Failed to load dashboard stats');
  }
  return (
    body.data || {
      totalUsers: 0,
      totalWorkers: 0,
      totalJobs: 0,
      onlineUsers: 0,
    }
  );
}

export async function getAdminWorkers() {
  const res = await fetch(`${BASE}/api/workers/admin`, {
    headers: { ...authHeaders() },
  });
  const body = await parseJsonSafe(res);
  if (!res.ok || body?.success === false) {
    throw new Error(body?.message || 'Failed to load workers');
  }
  return body.data || [];
}

export async function getAllUsers() {
  const res = await fetch(`${BASE}/api/users`, {
    headers: { ...authHeaders() },
  });
  if (!res.ok) throw new Error('Failed to load users');
  return res.json();
}

export async function updateUser(userId, payload) {
  const res = await fetch(`${BASE}/api/users/${userId}`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json', ...authHeaders() },
    body: JSON.stringify(payload),
  });
  if (!res.ok) {
    const body = await parseJsonSafe(res);
    throw new Error(body?.message || 'Failed to update user');
  }
  return res.json();
}

export async function blockUser(userId) {
  const res = await fetch(`${BASE}/api/users/${userId}`, {
    method: 'DELETE',
    headers: { ...authHeaders() },
  });
  const body = await parseJsonSafe(res);
  if (!res.ok || body?.success === false) {
    throw new Error(body?.message || 'Failed to update user status');
  }
  return body;
}

export async function verifyWorker(workerId, nicNumber, verificationDocFile, policeReportFile) {
  const formData = new FormData();
  formData.append('nicNumber', nicNumber);
  formData.append('verificationDocument', verificationDocFile);
  formData.append('policeReport', policeReportFile);

  const res = await fetch(`${BASE}/api/workers/${workerId}/verify`, {
    method: 'PUT',
    headers: { ...authHeaders() },
    body: formData,
  });
  const body = await parseJsonSafe(res);
  if (!res.ok || body?.success === false) {
    throw new Error(body?.message || 'Failed to verify worker');
  }
  return body.data;
}

export async function rejectWorker(workerId, rejectionReason) {
  const res = await fetch(`${BASE}/api/workers/${workerId}/reject`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json', ...authHeaders() },
    body: JSON.stringify({ rejectionReason }),
  });
  const body = await parseJsonSafe(res);
  if (!res.ok || body?.success === false) {
    throw new Error(body?.message || 'Failed to reject worker');
  }
  return body.data;
}

export async function getAllJobs() {
  const res = await fetch(`${BASE}/api/jobs/admin`, {
    headers: { ...authHeaders() },
  });
  const body = await parseJsonSafe(res);
  if (!res.ok) {
    throw new Error(body?.message || 'Failed to load jobs');
  }
  return body?.data ?? body ?? [];
}

export async function getAdminComplaints() {
  const res = await fetch(`${BASE}/api/admin/complaints`, {
    headers: { ...authHeaders() },
  });
  const body = await parseJsonSafe(res);
  if (!res.ok || body?.success === false) {
    throw new Error(body?.message || 'Failed to load complaints');
  }
  return body?.data ?? [];
}

export async function updateComplaintStatus(complaintId, status) {
  const res = await fetch(`${BASE}/api/admin/complaints/${complaintId}/status`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json', ...authHeaders() },
    body: JSON.stringify({ status }),
  });
  const body = await parseJsonSafe(res);
  if (!res.ok || body?.success === false) {
    throw new Error(body?.message || 'Failed to update complaint status');
  }
  return body?.data ?? body;
}

export async function updateJob(jobId, payload) {
  const res = await fetch(`${BASE}/api/jobs/${jobId}`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json', ...authHeaders() },
    body: JSON.stringify(payload),
  });
  const body = await parseJsonSafe(res);
  if (!res.ok) {
    throw new Error(body?.message || 'Failed to update job');
  }
  return body?.data ?? body;
}

export async function deleteJob(jobId) {
  const res = await fetch(`${BASE}/api/jobs/${jobId}`, {
    method: 'DELETE',
    headers: { ...authHeaders() },
  });
  const body = await parseJsonSafe(res);
  if (!res.ok) {
    throw new Error(body?.message || 'Failed to delete job');
  }
  return body?.data ?? body;
}

export async function updateProfile(payload) {
  const res = await fetch(`${BASE}/api/auth/me`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json', ...authHeaders() },
    body: JSON.stringify(payload),
  });
  const body = await parseJsonSafe(res);
  if (!res.ok || body?.success === false) {
    throw new Error(body?.message || 'Failed to update profile');
  }
  return body?.data ?? body;
}

export function resolveSafeUrl(url) {
  if (!url) return null;
  if (url.startsWith('/')) return `${BASE}${url}`;
  try {
    const parsed = new URL(url);
    if (parsed.protocol === 'http:' || parsed.protocol === 'https:') {
      return parsed.toString();
    }
  } catch {
    return null;
  }
  return null;
}
