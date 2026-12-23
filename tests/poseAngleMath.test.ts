import assert from "node:assert/strict";
import { describe, it } from "node:test";
import {
  DEFAULT_STANDING_ANGLES,
  PoseMatchDebouncer,
  angleDegrees,
  coachingHint,
  computeMatchScore,
  encodeAnglesJson,
  extractEightJointAngles,
  isPhoneLevel,
  parseAnglesJson,
  type JointAngleMap,
} from "../src/ml/poseAngleMath.ts";

const SAMPLE_POSE: JointAngleMap = {
  leftShoulder: 35,
  rightShoulder: 35,
  leftElbow: 115,
  rightElbow: 115,
  leftHip: 170,
  rightHip: 170,
  leftKnee: 175,
  rightKnee: 175,
};

describe("poseAngleMath", () => {
  it("computes right angle accurately via atan/dot product", () => {
    const deg = angleDegrees(1, 0, 0, 0, 0, 1);
    assert.ok(Math.abs(deg - 90) < 0.001);
  });

  it("returns 0 (never NaN) for degenerate and non-finite coordinates", () => {
    assert.equal(angleDegrees(0, 0, 0, 0, 0, 0), 0);
    assert.equal(angleDegrees(Number.NaN, 0, 0, 0, 1, 0), 0);
    assert.equal(angleDegrees(Number.POSITIVE_INFINITY, 0, 0, 0, 1, 0), 0);
  });

  it("exact match returns 100%", () => {
    const score = computeMatchScore(SAMPLE_POSE, SAMPLE_POSE);
    assert.ok(Math.abs(score - 100) < 0.001);
  });

  it("ignores occluded/missing joints without penalizing score", () => {
    const partial: JointAngleMap = {
      leftShoulder: 35,
      rightShoulder: 35,
      leftElbow: 115,
    };
    const score = computeMatchScore(SAMPLE_POSE, partial);
    assert.ok(Math.abs(score - 100) < 0.001);
  });

  it("filters out landmarks with likelihood < 0.6", () => {
    const angles = extractEightJointAngles({
      leftShoulder: { x: 0, y: 0, likelihood: 0.9 },
      leftElbow: { x: 1, y: 0, likelihood: 0.9 },
      leftWrist: { x: 1, y: 1, likelihood: 0.9 }, // leftElbow = 90° (valid)
      rightShoulder: { x: 0, y: 0, likelihood: 0.9 },
      rightElbow: { x: 1, y: 0, likelihood: 0.4 }, // low confidence -> ignored
      rightWrist: { x: 1, y: 1, likelihood: 0.9 },
    });

    assert.ok(angles.leftElbow !== undefined && Math.abs(angles.leftElbow - 90) < 0.001);
    assert.equal(angles.rightElbow, undefined);
  });

  it("returns 0 for empty, NaN, and Infinity score inputs", () => {
    assert.equal(computeMatchScore({}, SAMPLE_POSE), 0);
    assert.equal(computeMatchScore(SAMPLE_POSE, {}), 0);
    assert.equal(
      computeMatchScore(SAMPLE_POSE, {
        leftShoulder: Number.NaN,
        rightShoulder: Number.POSITIVE_INFINITY,
      }),
      0,
    );
    assert.equal(computeMatchScore(SAMPLE_POSE, SAMPLE_POSE, 0), 0);
  });

  it("round-trips valid angles JSON and drops invalid entries", () => {
    const parsed = parseAnglesJson(
      '{"leftShoulder": 42.5, "rightShoulder": -10, "leftElbow": 250, "rightElbow": "bad"}',
    );
    assert.deepEqual(parsed, { leftShoulder: 42.5 });

    const encoded = encodeAnglesJson(DEFAULT_STANDING_ANGLES);
    assert.deepEqual(parseAnglesJson(encoded), DEFAULT_STANDING_ANGLES);
  });

  it("produces coaching hint naming the joint furthest off target", () => {
    const hint = coachingHint(SAMPLE_POSE, {
      ...SAMPLE_POSE,
      rightElbow: 145, // 30° off
    });
    assert.equal(hint, "Adjust right elbow (30° off)");
    assert.equal(coachingHint(SAMPLE_POSE, SAMPLE_POSE), null);
  });

  it("evaluates phone tilt level within ±3°", () => {
    assert.equal(isPhoneLevel(0), true);
    assert.equal(isPhoneLevel(2.9), true);
    assert.equal(isPhoneLevel(-3.0), true);
    assert.equal(isPhoneLevel(3.2), false);
    assert.equal(isPhoneLevel(Number.NaN), false);
  });
});

describe("PoseMatchDebouncer", () => {
  it("locks only after 3 consecutive frames >= 85% and emits pulse once", () => {
    const debouncer = new PoseMatchDebouncer(85, 3);

    assert.equal(debouncer.update(86), false);
    assert.equal(debouncer.consecutiveFrames, 1);
    assert.equal(debouncer.isLocked, false);

    assert.equal(debouncer.update(90), false);
    assert.equal(debouncer.consecutiveFrames, 2);
    assert.equal(debouncer.isLocked, false);

    assert.equal(debouncer.update(88), true);
    assert.equal(debouncer.consecutiveFrames, 3);
    assert.equal(debouncer.isLocked, true);

    // Stay locked without re-firing haptic pulse.
    assert.equal(debouncer.update(94), false);
    assert.equal(debouncer.isLocked, true);
  });

  it("resets on score drop, NaN, or explicit reset", () => {
    const debouncer = new PoseMatchDebouncer();
    debouncer.update(90);
    debouncer.update(91);
    assert.equal(debouncer.consecutiveFrames, 2);

    debouncer.update(70);
    assert.equal(debouncer.consecutiveFrames, 0);
    assert.equal(debouncer.isLocked, false);

    debouncer.update(92);
    debouncer.update(Number.NaN);
    assert.equal(debouncer.consecutiveFrames, 0);
    assert.equal(debouncer.isLocked, false);

    debouncer.update(95);
    debouncer.reset();
    assert.equal(debouncer.consecutiveFrames, 0);
    assert.equal(debouncer.isLocked, false);
  });
});
