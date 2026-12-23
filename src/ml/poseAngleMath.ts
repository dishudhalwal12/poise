/**
 * Pure TypeScript 8-joint pose angle matching & 3-frame lock debounce engine.
 * Shared specification with Poise's Flutter/Android ML Kit pipeline:
 *  - Ignores landmarks with likelihood < 0.6
 *  - Compares 8 interior joint angles (left/right shoulder, elbow, hip, knee)
 *  - Safe against empty, degenerate, NaN, and Infinity inputs
 *  - Locks when match >= 85% for 3 consecutive frames (and phone level ±3°)
 */

export const TRACKED_JOINTS = [
  "leftShoulder",
  "rightShoulder",
  "leftElbow",
  "rightElbow",
  "leftHip",
  "rightHip",
  "leftKnee",
  "rightKnee",
] as const;

export type TrackedJoint = (typeof TRACKED_JOINTS)[number];
export type JointAngleMap = Partial<Record<TrackedJoint, number>>;

export const MIN_LANDMARK_LIKELIHOOD = 0.6;
export const MATCH_THRESHOLD_PERCENT = 85.0;
export const REQUIRED_CONSECUTIVE_FRAMES = 3;
export const LEVEL_TOLERANCE_DEGREES = 3.0;
export const ML_THROTTLE_MS = 180;
export const SENSOR_THROTTLE_MS = 100;

export interface Landmark2D {
  x: number;
  y: number;
  likelihood: number;
}

export interface PoseLandmarkSet {
  leftShoulder?: Landmark2D;
  rightShoulder?: Landmark2D;
  leftElbow?: Landmark2D;
  rightElbow?: Landmark2D;
  leftWrist?: Landmark2D;
  rightWrist?: Landmark2D;
  leftHip?: Landmark2D;
  rightHip?: Landmark2D;
  leftKnee?: Landmark2D;
  rightKnee?: Landmark2D;
  leftAnkle?: Landmark2D;
  rightAnkle?: Landmark2D;
}

/**
 * Interior angle (0°–180°) at vertex `b` formed by rays `b -> a` and `b -> c`.
 * Returns `0` for degenerate or non-finite inputs (never `NaN`).
 */
export function angleDegrees(
  ax: number,
  ay: number,
  bx: number,
  by: number,
  cx: number,
  cy: number,
): number {
  if (
    !Number.isFinite(ax) ||
    !Number.isFinite(ay) ||
    !Number.isFinite(bx) ||
    !Number.isFinite(by) ||
    !Number.isFinite(cx) ||
    !Number.isFinite(cy)
  ) {
    return 0;
  }

  const v1x = ax - bx;
  const v1y = ay - by;
  const v2x = cx - bx;
  const v2y = cy - by;

  const mag1 = Math.hypot(v1x, v1y);
  const mag2 = Math.hypot(v2x, v2y);
  if (!Number.isFinite(mag1) || !Number.isFinite(mag2) || mag1 < 1e-6 || mag2 < 1e-6) {
    return 0;
  }

  const cosTheta = Math.max(-1, Math.min(1, (v1x * v2x + v1y * v2y) / (mag1 * mag2)));
  const degrees = (Math.acos(cosTheta) * 180) / Math.PI;
  return Number.isFinite(degrees) ? degrees : 0;
}

/**
 * Extracts up to 8 joint angles from raw landmarks, ignoring any triplet
 * where a landmark is missing or has `likelihood < minLikelihood`.
 */
export function extractEightJointAngles(
  landmarks: PoseLandmarkSet,
  minLikelihood: number = MIN_LANDMARK_LIKELIHOOD,
): JointAngleMap {
  const out: JointAngleMap = {};

  const measure = (
    key: TrackedJoint,
    a?: Landmark2D,
    b?: Landmark2D,
    c?: Landmark2D,
  ) => {
    if (!a || !b || !c) return;
    if (
      !Number.isFinite(a.likelihood) ||
      !Number.isFinite(b.likelihood) ||
      !Number.isFinite(c.likelihood)
    ) {
      return;
    }
    if (
      a.likelihood < minLikelihood ||
      b.likelihood < minLikelihood ||
      c.likelihood < minLikelihood
    ) {
      return;
    }
    const angle = angleDegrees(a.x, a.y, b.x, b.y, c.x, c.y);
    if (Number.isFinite(angle) && angle >= 0 && angle <= 180) {
      out[key] = angle;
    }
  };

  measure("leftShoulder", landmarks.leftElbow, landmarks.leftShoulder, landmarks.leftHip);
  measure("rightShoulder", landmarks.rightElbow, landmarks.rightShoulder, landmarks.rightHip);
  measure("leftElbow", landmarks.leftShoulder, landmarks.leftElbow, landmarks.leftWrist);
  measure("rightElbow", landmarks.rightShoulder, landmarks.rightElbow, landmarks.rightWrist);
  measure("leftHip", landmarks.leftShoulder, landmarks.leftHip, landmarks.leftKnee);
  measure("rightHip", landmarks.rightShoulder, landmarks.rightHip, landmarks.rightKnee);
  measure("leftKnee", landmarks.leftHip, landmarks.leftKnee, landmarks.leftAnkle);
  measure("rightKnee", landmarks.rightHip, landmarks.rightKnee, landmarks.rightAnkle);

  return out;
}

/** Parses JSON target angles while filtering non-finite and out-of-range values. */
export function parseAnglesJson(anglesJson: string): JointAngleMap {
  try {
    const decoded: unknown = JSON.parse(anglesJson);
    if (!decoded || typeof decoded !== "object" || Array.isArray(decoded)) {
      return {};
    }
    const record = decoded as Record<string, unknown>;
    const result: JointAngleMap = {};
    for (const joint of TRACKED_JOINTS) {
      const raw = record[joint];
      if (typeof raw === "number" && Number.isFinite(raw) && raw >= 0 && raw <= 180) {
        result[joint] = raw;
      }
    }
    return result;
  } catch {
    return {};
  }
}

/** Encodes a joint angle map rounded to 1 decimal place. */
export function encodeAnglesJson(angles: JointAngleMap): string {
  const rounded: JointAngleMap = {};
  for (const joint of TRACKED_JOINTS) {
    const value = angles[joint];
    if (typeof value === "number" && Number.isFinite(value)) {
      rounded[joint] = Number(Math.max(0, Math.min(180, value)).toFixed(1));
    }
  }
  return JSON.stringify(rounded);
}

/**
 * Computes a 0–100% similarity score comparing `detected` against `target`.
 * Only finite joints present in both maps contribute. Never returns `NaN`.
 */
export function computeMatchScore(
  target: JointAngleMap,
  detected: JointAngleMap,
  maxToleranceDegrees: number = 45.0,
): number {
  if (!Number.isFinite(maxToleranceDegrees) || maxToleranceDegrees <= 0) {
    return 0;
  }

  let compared = 0;
  let similaritySum = 0;

  for (const joint of TRACKED_JOINTS) {
    const expected = target[joint];
    const actual = detected[joint];
    if (expected === undefined || actual === undefined) continue;
    if (!Number.isFinite(expected) || !Number.isFinite(actual)) continue;

    const diff = Math.abs(expected - actual);
    const similarity = Math.max(0, Math.min(1, 1 - diff / maxToleranceDegrees));
    similaritySum += similarity;
    compared += 1;
  }

  if (compared === 0) return 0;
  const score = (similaritySum / compared) * 100;
  return Number.isFinite(score) ? Math.max(0, Math.min(100, score)) : 0;
}

const JOINT_LABELS: Record<TrackedJoint, string> = {
  leftShoulder: "left shoulder",
  rightShoulder: "right shoulder",
  leftElbow: "left elbow",
  rightElbow: "right elbow",
  leftHip: "left hip",
  rightHip: "right hip",
  leftKnee: "left knee",
  rightKnee: "right knee",
};

/** Returns a short coaching tip naming the joint furthest from target. */
export function coachingHint(
  target: JointAngleMap,
  detected: JointAngleMap,
): string | null {
  let worstJoint: TrackedJoint | null = null;
  let worstDiff = 0;

  for (const joint of TRACKED_JOINTS) {
    const expected = target[joint];
    const actual = detected[joint];
    if (expected === undefined || actual === undefined) continue;
    if (!Number.isFinite(expected) || !Number.isFinite(actual)) continue;

    const diff = Math.abs(expected - actual);
    if (diff > worstDiff) {
      worstDiff = diff;
      worstJoint = joint;
    }
  }

  if (!worstJoint || worstDiff < 12) return null;
  return `Adjust ${JOINT_LABELS[worstJoint]} (${Math.round(worstDiff)}° off)`;
}

/** Returns `true` when phone lateral roll angle is within ±toleranceDeg. */
export function isPhoneLevel(
  tiltDegrees: number,
  toleranceDeg: number = LEVEL_TOLERANCE_DEGREES,
): boolean {
  return Number.isFinite(tiltDegrees) && Math.abs(tiltDegrees) <= toleranceDeg;
}

/** Default neutral standing target angles when a reference photo has no precomputed map. */
export const DEFAULT_STANDING_ANGLES: JointAngleMap = {
  leftShoulder: 30,
  rightShoulder: 30,
  leftElbow: 160,
  rightElbow: 160,
  leftHip: 172,
  rightHip: 172,
  leftKnee: 175,
  rightKnee: 175,
};

/**
 * Stateful 3-frame lock debouncer.
 * Emits `true` only on the frame that transitions from unlocked → locked so
 * haptic vibration fires once instead of buzzing continuously.
 */
export class PoseMatchDebouncer {
  readonly thresholdPercent: number;
  readonly requiredFrames: number;
  private _consecutiveFrames = 0;
  private _isLocked = false;

  constructor(
    thresholdPercent: number = MATCH_THRESHOLD_PERCENT,
    requiredFrames: number = REQUIRED_CONSECUTIVE_FRAMES,
  ) {
    this.thresholdPercent = thresholdPercent;
    this.requiredFrames = requiredFrames;
  }

  get consecutiveFrames(): number {
    return this._consecutiveFrames;
  }

  get isLocked(): boolean {
    return this._isLocked;
  }

  update(scorePercent: number): boolean {
    const safeScore = Number.isFinite(scorePercent) ? scorePercent : 0;
    if (safeScore >= this.thresholdPercent) {
      this._consecutiveFrames = Math.min(this.requiredFrames, this._consecutiveFrames + 1);
    } else {
      this._consecutiveFrames = 0;
    }

    const wasLocked = this._isLocked;
    this._isLocked = this._consecutiveFrames >= this.requiredFrames;
    return this._isLocked && !wasLocked;
  }

  reset(): void {
    this._consecutiveFrames = 0;
    this._isLocked = false;
  }
}
