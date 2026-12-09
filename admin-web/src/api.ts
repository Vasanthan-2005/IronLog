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

const DEFAULT_API_BASE =
  (import.meta.env.VITE_ADMIN_API_BASE_URL as string | undefined)?.trim() ||
  'http://localhost:8787';

const SESSION_STORAGE_KEY = 'ironlog_admin_session_v1';
const API_BASE_STORAGE_KEY = 'ironlog_admin_api_base_v1';

export function getSavedApiBase(): string {
  return localStorage.getItem(API_BASE_STORAGE_KEY) || DEFAULT_API_BASE;
}

export function setSavedApiBase(url: string): void {
  localStorage.setItem(API_BASE_STORAGE_KEY, url.trim().replace(/\/+$/, ''));
}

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
  baseUrl: string,
  path: string,
  {
    method = 'GET',
    token,
    body,
  }: { method?: string; token?: string; body?: unknown } = {},
): Promise<T> {
  const cleanBase = baseUrl.trim().replace(/\/+$/, '');
  const res = await fetch(`${cleanBase}${path}`, {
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
  baseUrl: string,
  email: string,
  password: string,
): Promise<AdminSession> {
  return apiRequest<AdminSession>(baseUrl, '/api/v1/admin/login', {
    method: 'POST',
    body: { email, password },
  });
}

export async function fetchAdminOverview(
  baseUrl: string,
  token: string,
): Promise<AdminOverviewResponse> {
  return apiRequest<AdminOverviewResponse>(baseUrl, '/api/v1/admin/overview', {
    token,
  });
}

export async function fetchAdminUsers(
  baseUrl: string,
  token: string,
  params: { q?: string; status?: string; page?: number; limit?: number },
): Promise<AdminUsersListResponse> {
  const qs = new URLSearchParams();
  if (params.q) qs.set('q', params.q);
  if (params.status) qs.set('status', params.status);
  if (params.page) qs.set('page', String(params.page));
  if (params.limit) qs.set('limit', String(params.limit));
  return apiRequest<AdminUsersListResponse>(
    baseUrl,
    `/api/v1/admin/users?${qs.toString()}`,
    { token },
  );
}

export async function fetchAdminUserDetail(
  baseUrl: string,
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
    baseUrl,
    `/api/v1/admin/users/${encodeURIComponent(userId)}?${qs.toString()}`,
    { token },
  );
}
