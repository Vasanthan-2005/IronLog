export interface AdminSession {
  accessToken: string;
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
  label: string;
  workouts: number;
  volumeKg: number;
  repsWorkload: number;
  timedSeconds: number;
  completedSets: number;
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
    totalRepsWorkload: number;
    totalTimedDurationSeconds: number;
    volumeTrend: WorkoutVolumeTrendPoint[];
    consistencyHeatmap?: ConsistencyHeatmapDay[];
    weeklyComparisons?: PeriodComparisonBucket[];
    monthlyComparisons?: PeriodComparisonBucket[];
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

export function loadSavedAdminSession(): AdminSession | null {
  try {
    const raw = window.localStorage.getItem(SESSION_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as AdminSession;
    if (!parsed?.accessToken || !parsed.expiresAtMs || parsed.expiresAtMs <= Date.now()) {
      window.localStorage.removeItem(SESSION_KEY);
      return null;
    }
    return parsed;
  } catch {
    return null;
  }
}

export function saveAdminSession(session: AdminSession | null): void {
  try {
    if (!session) {
      window.localStorage.removeItem(SESSION_KEY);
      return;
    }
    window.localStorage.setItem(SESSION_KEY, JSON.stringify(session));
  } catch {
    // Ignore storage quota exceptions cleanly.
  }
}

function sleep(ms: number) {
  return new Promise((resolve) => window.setTimeout(resolve, ms));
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
      const data = await res.json().catch(() => ({}));
      if (res.ok) {
        return data as T;
      }
      const isWakeStatus = res.status === 502 || res.status === 503 || res.status === 504;
      if (isWakeStatus && attempt < maxWakeRetries) {
        onRetryStatus?.(
          `Backend server waking up (HTTP ${res.status}). Retrying attempt ${attempt + 2}...`,
        );
        await sleep(1800 * (attempt + 1));
        continue;
      }
      throw new Error(data?.error || `HTTP ${res.status}`);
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
