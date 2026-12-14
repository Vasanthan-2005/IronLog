export interface AdminSession {
  accessToken: string;
  refreshToken?: string;
  expiresAtMs: number;
  admin: {
    email: string;
    role: string;
  };
}

export interface AnatomyProfileDto {
  subMuscleScores: Record<string, number>;
  parentScores: Record<string, number>;
  parentSetCounts: Record<string, number>;
  primarySubKeys: string[];
  secondarySubKeys: string[];
  muscleDistribution: Array<{
    muscleSlug: string;
    intensity: number;
    completedSets: number;
    volumeKg: number;
    timedSeconds: number;
  }>;
}

export interface BodyMeasurementDto {
  id: string;
  measuredAtMs: number;
  bodyWeightGrams?: number | null;
  bodyFatBasisPoints?: number | null;
  neckMm?: number | null;
  shouldersMm?: number | null;
  chestMm?: number | null;
  leftBicepsMm?: number | null;
  rightBicepsMm?: number | null;
  leftForearmMm?: number | null;
  rightForearmMm?: number | null;
  waistMm?: number | null;
  abdomenMm?: number | null;
  hipsMm?: number | null;
  leftThighMm?: number | null;
  rightThighMm?: number | null;
  leftCalfMm?: number | null;
  rightCalfMm?: number | null;
  notes?: string;
}

export interface MonthlyReportBucket {
  monthKey: string;
  label: string;
  workouts: number;
  volumeKg: number;
  totalSets: number;
  totalReps: number;
  timedSeconds: number;
  activeDays: number;
  activeUsers?: number;
}

export interface YearlyReportBucket {
  yearKey: string;
  label: string;
  workouts: number;
  volumeKg: number;
  totalSets: number;
  totalReps: number;
  timedSeconds: number;
  activeDays: number;
  activeUsers?: number;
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
  monthlyReports?: MonthlyReportBucket[];
  yearlyReports?: YearlyReportBucket[];
  muscleGroupVolume?: Array<{
    muscleSlug: string;
    volumeKg: number;
  }>;
  topExercises?: Array<{
    exerciseName: string;
    primaryMuscleSlug: string;
    completedSets: number;
    totalVolumeKg: number;
    maxWeightKg: number;
  }>;
  recentActivity: Array<{
    type: 'workout' | 'food' | 'sync';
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
  registeredAtMs: number;
  lastLoginAtMs: number | null;
  lastSyncAtMs: number | null;
  lastActivityAtMs: number | null;
  totalWorkouts: number;
  totalFoodEntries: number;
  totalVolumeKg: number;
  totalRepsWorkload: number;
  totalTimedDurationSeconds: number;
  accountStatus: string;
  gender?: string;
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

export interface WorkoutVolumeTrendPoint {
  workoutId: string;
  dateKey: string;
  startedAtMs: number;
  volumeKg: number;
  repsWorkload: number;
  timedSeconds: number;
  completedSets?: number;
}

export interface ConsistencyHeatmapDay {
  dateKey: string;
  workouts: number;
  volumeKg: number;
  repsWorkload: number;
  timedSeconds: number;
  completedSets: number;
}

export interface PeriodComparisonBucket {
  weekStartKey?: string;
  monthKey?: string;
  yearKey?: string;
  label: string;
  workouts: number;
  volumeKg: number;
  repsWorkload: number;
  timedSeconds: number;
  completedSets: number;
  activeDays?: number;
}

export interface StrengthProgressionExercise {
  exerciseName: string;
  exerciseType: string;
  primaryMuscleSlug: string;
  maxWeightKg: number;
  estimatedOneRepMaxKg: number;
  points: Array<{
    dateKey: string;
    startedAtMs: number;
    topWeightKg: number;
    estOneRepMaxKg: number;
    volumeKg: number;
    reps: number;
  }>;
}

export interface PrTimelineItem {
  dateKey: string;
  startedAtMs: number;
  exerciseName: string;
  recordType: 'heaviest_weight' | 'longest_duration' | 'most_reps' | string;
  valueLabel: string;
  valueNumeric: number;
}

export interface AdminUserDetailResponse {
  overview: {
    userId: string;
    displayName: string;
    email: string;
    photoUrl: string | null;
    accountStatus: string;
    registeredAtMs: number;
    lastLoginAtMs: number | null;
    lastSyncAtMs: number | null;
    lastActivityAtMs: number | null;
    fitnessProfile: {
      gender?: string;
      heightMm?: number | null;
      currentWeightGrams?: number | null;
      targetWeightGrams?: number | null;
      weeklyWorkoutGoal?: number | null;
    };
    nutritionTargets: {
      caloriesKcal?: number;
      proteinGrams?: number;
      carbsGrams?: number;
      fatGrams?: number;
      fiberGrams?: number;
    };
    settings: {
      weightUnit?: string;
      bodyModel?: string;
      weekStartDay?: number;
    };
    latestMeasurement: BodyMeasurementDto | null;
    bodyMeasurements: BodyMeasurementDto[];
  };
  workoutAnalytics: {
    totalCompletedWorkouts: number;
    workoutsPerWeek: number;
    currentWeekWorkouts: number;
    currentWeekVolumeKg: number;
    totalVolumeKg: number;
    totalCompletedSets?: number;
    totalRepsCount?: number;
    totalRepsWorkload: number;
    totalTimedDurationSeconds: number;
    volumeTrend: WorkoutVolumeTrendPoint[];
    consistencyHeatmap?: ConsistencyHeatmapDay[];
    weeklyComparisons?: PeriodComparisonBucket[];
    monthlyComparisons?: PeriodComparisonBucket[];
    yearlyComparisons?: PeriodComparisonBucket[];
    strengthProgression?: StrengthProgressionExercise[];
    prTimeline?: PrTimelineItem[];
    exerciseBreakdown: Array<{
      exerciseName: string;
      exerciseType: string;
      primaryMuscleSlug: string;
      sessions: number;
      completedSets: number;
      maxWeightKg: number;
      estimatedOneRepMaxKg?: number;
      bestDurationSeconds?: number;
      totalReps: number;
      totalTimedSeconds: number;
      totalVolumeKg: number;
    }>;
    muscleDistribution: AnatomyProfileDto['muscleDistribution'];
    anatomyProfile: AnatomyProfileDto;
    weeklyAnatomyProfile: AnatomyProfileDto;
    workouts: Array<{
      id: string;
      name: string;
      startedAtMs: number;
      durationSeconds: number;
      warmupMinutes?: number;
      cooldownMinutes?: number;
      volumeKg: number;
      repsWorkload: number;
      timedSeconds: number;
      completedSetCount: number;
      exercises: Array<{
        exerciseName: string;
        exerciseType: string;
        primaryMuscleSlug?: string;
        secondaryMuscleSlugs?: string[];
        sets: Array<{
          id: string;
          weightGrams?: number | null;
          effectiveLoadGrams?: number | null;
          reps?: number | null;
          durationSeconds?: number | null;
          isCompleted?: boolean;
        }>;
      }>;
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
      totalFiberGrams: number;
      entryCount: number;
    }>;
    entries: Array<{
      id: string;
      loggedDateKey: string;
      loggedAtMs: number;
      mealCategory: string;
      foodName: string;
      quantity: number;
      unit: string;
      estimatedGrams?: number | null;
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
      workoutCount: number;
      totalWeightedVolumeGramReps: number;
      totalRepsWorkload: number;
      totalTimedDurationSeconds: number;
      caloriesConsumed: number;
      proteinGrams: number;
      foodEntryCount: number;
    }>;
    recentSyncLogs: Array<{
      syncBatchId: string;
      processedCount: number;
      triggerSource: string;
      syncedAtMs: number;
    }>;
  };
}

function normalizeApiBaseUrl(raw: string | undefined): string {
  const trimmed = String(raw || '').trim().replace(/\/+$/, '');
  if (!trimmed) return 'https://ironlog-jgxq.onrender.com';
  if (/^https?:\/\//i.test(trimmed)) return trimmed;
  return `https://${trimmed}`;
}

export const ADMIN_API_BASE_URL = normalizeApiBaseUrl(
  import.meta.env.VITE_ADMIN_API_BASE_URL as string | undefined,
);

const SESSION_KEY = 'ironlog_admin_session_v2';
let activeRefreshPromise: Promise<AdminSession | null> | null = null;
const sessionListeners = new Set<(session: AdminSession | null) => void>();

export function subscribeAdminSession(listener: (session: AdminSession | null) => void): () => void {
  sessionListeners.add(listener);
  return () => sessionListeners.delete(listener);
}

export function loadSavedAdminSession(): AdminSession | null {
  try {
    const raw = window.localStorage.getItem(SESSION_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as AdminSession;
    if (!parsed?.accessToken && !parsed?.refreshToken) {
      window.localStorage.removeItem(SESSION_KEY);
      return null;
    }
    // Keep saved session across expiry/refresh/offline so user never gets randomly logged out;
    // valid refresh happens seamlessly on next API call via refreshToken.
    return parsed;
  } catch {
    return null;
  }
}

export function saveAdminSession(session: AdminSession | null): void {
  try {
    if (!session) {
      window.localStorage.removeItem(SESSION_KEY);
    } else {
      window.localStorage.setItem(SESSION_KEY, JSON.stringify(session));
    }
  } catch {
    // Ignore storage quota exceptions cleanly.
  }
  for (const fn of sessionListeners) {
    try {
      fn(session);
    } catch {
      // Ignore listener errors.
    }
  }
}

export class AdminAuthRevokedError extends Error {
  constructor(message = 'Session expired. Please sign in again.') {
    super(message);
    this.name = 'AdminAuthRevokedError';
  }
}

function sleep(ms: number) {
  return new Promise((resolve) => window.setTimeout(resolve, ms));
}

async function rawFetchJson<T>(
  path: string,
  options: {
    method?: 'GET' | 'POST';
    token?: string;
    body?: unknown;
    onRetryStatus?: (msg: string) => void;
    timeoutMs?: number;
  } = {},
): Promise<{ status: number; data: T & { error?: string; code?: string } }> {
  const { method = 'GET', token, body, onRetryStatus, timeoutMs = 26000 } = options;
  const isLocal =
    ADMIN_API_BASE_URL.includes('127.0.0.1') || ADMIN_API_BASE_URL.includes('localhost');
  const maxWakeRetries = isLocal ? 0 : 2;
  const fullUrl = `${ADMIN_API_BASE_URL}${path.startsWith('/') ? path : `/${path}`}`;

  for (let attempt = 0; attempt <= maxWakeRetries; attempt++) {
    const controller = new AbortController();
    const timer = window.setTimeout(() => controller.abort(), timeoutMs);
    try {
      const res = await fetch(fullUrl, {
        method,
        signal: controller.signal,
        headers: {
          'Content-Type': 'application/json',
          ...(token ? { Authorization: `Bearer ${token}` } : {}),
        },
        ...(body !== undefined ? { body: JSON.stringify(body) } : {}),
      });
      const data = (await res.json().catch(() => ({}))) as T & { error?: string; code?: string };
      const isWakeStatus = res.status === 502 || res.status === 503 || res.status === 504;
      if (isWakeStatus && attempt < maxWakeRetries) {
        onRetryStatus?.(
          `Backend server waking up (HTTP ${res.status}). Retrying attempt ${attempt + 2}...`,
        );
        await sleep(1800 * (attempt + 1));
        continue;
      }
      return { status: res.status, data };
    } catch (err) {
      const isAbort = err instanceof Error && err.name === 'AbortError';
      const isNetworkErr = err instanceof TypeError || isAbort;
      if (isNetworkErr && !isLocal && attempt < maxWakeRetries) {
        onRetryStatus?.(
          `Cloud backend sleeping or warming up. Retrying attempt ${attempt + 2}...`,
        );
        await sleep(1800 * (attempt + 1));
        continue;
      }
      if (isAbort) {
        throw new Error('Backend request timed out while waking up. Retry in a moment.');
      }
      throw err;
    } finally {
      window.clearTimeout(timer);
    }
  }
  throw new Error('Request failed after retries.');
}

export async function refreshAdminSession(): Promise<AdminSession | null> {
  if (activeRefreshPromise) return activeRefreshPromise;
  activeRefreshPromise = (async () => {
    const current = loadSavedAdminSession();
    if (!current?.refreshToken) return null;
    try {
      const { status, data } = await rawFetchJson<AdminSession>('/api/v1/admin/refresh', {
        method: 'POST',
        body: { refreshToken: current.refreshToken },
      });
      if (status >= 200 && status < 300 && data?.accessToken) {
        const merged: AdminSession = {
          accessToken: data.accessToken,
          refreshToken: data.refreshToken || current.refreshToken,
          expiresAtMs: data.expiresAtMs || Date.now() + 7 * 86400 * 1000,
          admin: data.admin || current.admin,
        };
        saveAdminSession(merged);
        return merged;
      }
      return null;
    } catch {
      // Network/offline error during refresh must never clear local session.
      return current;
    } finally {
      activeRefreshPromise = null;
    }
  })();
  return activeRefreshPromise;
}

async function apiRequest<T>(
  path: string,
  options: {
    method?: 'GET' | 'POST';
    token?: string;
    body?: unknown;
    onRetryStatus?: (msg: string) => void;
    timeoutMs?: number;
  } = {},
): Promise<T> {
  const isAuthEndpoint = path.includes('/admin/login') || path.includes('/admin/refresh');
  let activeToken = options.token;

  if (!isAuthEndpoint && activeToken) {
    const saved = loadSavedAdminSession();
    if (saved?.refreshToken && saved.expiresAtMs - 120_000 <= Date.now()) {
      const refreshed = await refreshAdminSession();
      if (refreshed?.accessToken) {
        activeToken = refreshed.accessToken;
      }
    }
  }

  let { status, data } = await rawFetchJson<T>(path, { ...options, token: activeToken });

  // Transparently refresh once on 401/403 before failing.
  if (!isAuthEndpoint && (status === 401 || status === 403)) {
    const saved = loadSavedAdminSession();
    if (saved?.refreshToken) {
      const refreshed = await refreshAdminSession();
      if (refreshed?.accessToken && refreshed.accessToken !== activeToken) {
        const retried = await rawFetchJson<T>(path, { ...options, token: refreshed.accessToken });
        status = retried.status;
        data = retried.data;
      } else if (refreshed === null) {
        throw new AdminAuthRevokedError(data?.error || 'Admin session expired.');
      }
    }
  }

  if (status >= 200 && status < 300) {
    return data as T;
  }
  throw new Error(data?.error || `HTTP ${status}`);
}

export async function adminLogout(refreshToken?: string): Promise<void> {
  try {
    if (refreshToken) {
      await rawFetchJson('/api/v1/admin/logout', {
        method: 'POST',
        body: { refreshToken },
        timeoutMs: 8000,
      });
    }
  } catch {
    // Offline logout still completes locally.
  } finally {
    saveAdminSession(null);
  }
}

export async function adminLogin(
  email: string,
  password: string,
  onRetryStatus?: (msg: string) => void,
): Promise<AdminSession> {
  return apiRequest<AdminSession>('/api/v1/admin/login', {
    method: 'POST',
    body: { email, password },
    onRetryStatus,
  });
}

export async function fetchAdminOverview(token: string): Promise<AdminOverviewResponse> {
  return apiRequest<AdminOverviewResponse>('/api/v1/admin/overview', { token });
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
  return apiRequest<AdminUsersListResponse>(`/api/v1/admin/users?${qs.toString()}`, {
    token,
  });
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
    weekStartDay?: number;
  } = {},
): Promise<AdminUserDetailResponse> {
  const qs = new URLSearchParams();
  if (params.fromMs != null) qs.set('fromMs', String(params.fromMs));
  if (params.toMs != null) qs.set('toMs', String(params.toMs));
  if (params.workoutsPage) qs.set('workoutsPage', String(params.workoutsPage));
  if (params.nutritionPage) qs.set('nutritionPage', String(params.nutritionPage));
  if (params.limit) qs.set('limit', String(params.limit));
  if (params.weekStartDay) qs.set('weekStartDay', String(params.weekStartDay));
  return apiRequest<AdminUserDetailResponse>(
    `/api/v1/admin/users/${encodeURIComponent(userId)}?${qs.toString()}`,
    { token },
  );
}
