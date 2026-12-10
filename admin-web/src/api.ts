export interface AdminSession {
  accessToken: string;
  expiresAtMs: number;
  admin: {
    email: string;
    role: 'admin';
  };
}

export interface AdminOverviewResponse {
  kpis: {
    totalUsers: number;
    activeUsers7d: number;
    totalWorkouts: number;
    totalFoodEntries: number;
    totalVolumeKg: number;
    totalRepsWorkload: number;
    totalTimedDurationSeconds: number;
  };
  syncStatus: {
    totalSyncBatches: number;
    usersSynced24h: number;
    usersNeverSynced: number;
    lastGlobalSyncAtMs: number | null;
  };
  userGrowth: Array<{
    dateKey: string;
    newUsers: number;
    cumulativeUsers: number;
  }>;
  dailyActivityStats: Array<{
    dateKey: string;
    workouts: number;
    foodEntries: number;
    volumeKg: number;
    timedSeconds: number;
    caloriesConsumed: number;
  }>;
  recentActivity: Array<{
    type: string;
    userId: string;
    userName: string;
    title: string;
    timestampMs: number;
    meta: string;
  }>;
}

export interface AdminUserSummary {
  userId: string;
  displayName: string;
  email: string;
  photoUrl: string | null;
  accountStatus: string;
  registeredAtMs: number;
  lastLoginAtMs: number;
  lastSyncAtMs: number | null;
  lastActivityAtMs: number | null;
  totalWorkouts: number;
  totalFoodEntries: number;
  totalVolumeKg: number;
  totalRepsWorkload: number;
  totalTimedDurationSeconds: number;
}

export interface PaginationMeta {
  page: number;
  limit: number;
  total: number;
  totalPages: number;
}

export interface AdminUsersListResponse {
  users: AdminUserSummary[];
  pagination: PaginationMeta;
}

export interface AdminUserDetailResponse {
  overview: {
    userId: string;
    displayName: string;
    email: string;
    photoUrl: string | null;
    accountStatus: string;
    registeredAtMs: number;
    lastLoginAtMs: number;
    lastSyncAtMs: number | null;
    lastActivityAtMs: number | null;
    fitnessProfile: Record<string, number | string | undefined>;
    nutritionTargets: Record<string, number | undefined>;
  };
  workoutAnalytics: {
    totalCompletedWorkouts: number;
    totalVolumeKg: number;
    totalRepsWorkload: number;
    totalTimedDurationSeconds: number;
    volumeTrend: Array<{
      workoutId: string;
      dateKey: string;
      startedAtMs: number;
      volumeKg: number;
      repsWorkload: number;
      timedSeconds: number;
    }>;
    exerciseBreakdown: Array<{
      exerciseName: string;
      exerciseType: string;
      completedSets: number;
      maxWeightKg: number;
      totalReps: number;
      totalTimedSeconds: number;
      totalVolumeKg: number;
    }>;
    workouts: Array<{
      id: string;
      name: string;
      startedAtMs: number;
      durationSeconds: number;
      volumeKg: number;
      repsWorkload: number;
      timedSeconds: number;
      completedSetCount: number;
    }>;
    pagination: PaginationMeta;
  };
  nutritionAnalytics: {
    totalCalories: number;
    avgDailyCalories: number;
    totalFoodEntries: number;
    dailyTrends: Array<{
      dateKey: string;
      totalCaloriesKcal: number;
      totalProteinGrams: number;
      totalCarbsGrams: number;
      totalFatGrams: number;
      entryCount: number;
    }>;
    entries: Array<{
      id: string;
      loggedDateKey: string;
      mealCategory: string;
      foodName: string;
      quantity: number;
      unit: string;
      caloriesKcal: number;
      proteinGrams: number;
      carbsGrams: number;
      fatGrams: number;
    }>;
    pagination: PaginationMeta;
  };
  activityAnalytics: {
    activeDaysCount: number;
    dailyActivities: Array<{
      dateKey: string;
      workoutCount?: number;
      totalWeightedVolumeGramReps?: number;
      totalRepsWorkload?: number;
      totalTimedDurationSeconds?: number;
      caloriesConsumed?: number;
      foodEntryCount?: number;
      bodyWeightGrams?: number | null;
    }>;
    recentSyncLogs: Array<{
      syncBatchId: string;
      processedCount: number;
      triggerSource: string;
      syncedAtMs: number;
    }>;
  };
}

function normalizeApiBaseUrl(rawUrl?: string): string {
  const raw = (rawUrl?.trim() || 'http://localhost:8787').replace(/\/+$/, '');
  try {
    const parsed = new URL(raw);
    if (
      parsed.protocol === 'https:' &&
      (parsed.hostname === 'localhost' || parsed.hostname === '127.0.0.1')
    ) {
      parsed.protocol = 'http:';
    }
    return parsed.toString().replace(/\/+$/, '');
  } catch {
    return raw;
  }
}

export const ADMIN_API_BASE_URL = normalizeApiBaseUrl(
  import.meta.env.VITE_ADMIN_API_BASE_URL as string | undefined,
);

const SESSION_STORAGE_KEY = 'ironlog_admin_session_v1';

export function loadSavedAdminSession(): AdminSession | null {
  try {
    const raw = sessionStorage.getItem(SESSION_STORAGE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as AdminSession;
    if (!parsed?.accessToken || Date.now() >= parsed.expiresAtMs) {
      sessionStorage.removeItem(SESSION_STORAGE_KEY);
      return null;
    }
    return parsed;
  } catch {
    return null;
  }
}

export function saveAdminSession(session: AdminSession | null): void {
  if (!session) {
    sessionStorage.removeItem(SESSION_STORAGE_KEY);
  } else {
    sessionStorage.setItem(SESSION_STORAGE_KEY, JSON.stringify(session));
  }
}

async function apiRequest<T>(
  path: string,
  {
    method = 'GET',
    token,
    body,
  }: { method?: string; token?: string; body?: unknown } = {},
): Promise<T> {
  const res = await fetch(`${ADMIN_API_BASE_URL}${path}`, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    ...(body !== undefined ? { body: JSON.stringify(body) } : {}),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw new Error(data?.error || `HTTP ${res.status}`);
  }
  return data as T;
}

export async function adminLogin(
  email: string,
  password: string,
): Promise<AdminSession> {
  return apiRequest<AdminSession>('/api/v1/admin/login', {
    method: 'POST',
    body: { email, password },
  });
}

export async function fetchAdminOverview(
  token: string,
): Promise<AdminOverviewResponse> {
  return apiRequest<AdminOverviewResponse>('/api/v1/admin/overview', {
    token,
  });
}

export async function fetchAdminUsers(
  token: string,
  params: { q?: string; status?: string; page?: number; limit?: number },
): Promise<AdminUsersListResponse> {
  const qs = new URLSearchParams();
  if (params.q) qs.set('q', params.q);
  if (params.status) qs.set('status', params.status);
  if (params.page) qs.set('page', String(params.page));
  if (params.limit) qs.set('limit', String(params.limit));
  return apiRequest<AdminUsersListResponse>(
    `/api/v1/admin/users?${qs.toString()}`,
    { token },
  );
}

export async function fetchAdminUserDetail(
  token: string,
  userId: string,
  params: {
    fromMs?: number | null;
    toMs?: number | null;
    workoutsPage?: number;
    nutritionPage?: number;
    limit?: number;
  } = {},
): Promise<AdminUserDetailResponse> {
  const qs = new URLSearchParams();
  if (params.fromMs != null) qs.set('fromMs', String(params.fromMs));
  if (params.toMs != null) qs.set('toMs', String(params.toMs));
  if (params.workoutsPage) qs.set('workoutsPage', String(params.workoutsPage));
  if (params.nutritionPage) qs.set('nutritionPage', String(params.nutritionPage));
  if (params.limit) qs.set('limit', String(params.limit));
  return apiRequest<AdminUserDetailResponse>(
    `/api/v1/admin/users/${encodeURIComponent(userId)}?${qs.toString()}`,
    { token },
  );
}
