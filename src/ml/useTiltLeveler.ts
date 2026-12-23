import { useEffect, useRef, useState } from "react";
import { LEVEL_TOLERANCE_DEGREES, SENSOR_THROTTLE_MS, isPhoneLevel } from "./poseAngleMath";

export interface TiltState {
  tiltDegrees: number;
  isLevel: boolean;
  available: boolean;
}

/**
 * Throttled (100ms) horizon tilt-leveler hook using WebView accelerometer
 * (`devicemotion`) / orientation (`deviceorientation`) events. Falls back
 * gracefully to `available: false` on desktop browsers without sensors.
 */
export function useTiltLeveler(enabled: boolean = true): TiltState {
  const [state, setState] = useState<TiltState>({
    tiltDegrees: 0,
    isLevel: true,
    available: false,
  });
  const lastUpdateRef = useRef(0);

  useEffect(() => {
    if (!enabled || typeof window === "undefined") return;

    const handleMotion = (event: DeviceMotionEvent) => {
      const accel = event.accelerationIncludingGravity;
      if (!accel || accel.x == null || accel.y == null) return;
      const now = Date.now();
      if (now - lastUpdateRef.current < SENSOR_THROTTLE_MS) return;
      lastUpdateRef.current = now;

      const rollDegrees = (Math.atan2(accel.x, accel.y) * 180) / Math.PI;
      if (!Number.isFinite(rollDegrees)) return;

      setState({
        tiltDegrees: rollDegrees,
        isLevel: isPhoneLevel(rollDegrees, LEVEL_TOLERANCE_DEGREES),
        available: true,
      });
    };

    window.addEventListener("devicemotion", handleMotion);
    return () => {
      window.removeEventListener("devicemotion", handleMotion);
    };
  }, [enabled]);

  return state;
}
